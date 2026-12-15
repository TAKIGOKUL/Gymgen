import { Hono } from 'hono';
import type { Context } from 'hono';
import type { Db } from './db.ts';
import { tx } from './db.ts';
import type { Auth } from './auth.ts';
import { istDay, istWeekday } from './clock.ts';
import { checkPassword, hashPassword, newToken, sha256, sixDigits } from './secrets.ts';

export const CODE_TTL_H = 6;
export const DESK_SESSION_DAYS = 30;
const MAX_FAILS = 5;
const LOCK_MIN = 15;

type Env = { Variables: { userId: string; deskGym: string } };
const uuid = () => crypto.randomUUID();
const bad = (c: Context, status: 400 | 401 | 403 | 404 | 409 | 423, error: string) => c.json({ error }, status);

export function makeApp(db: Db, auth: Auth, now: () => Date = () => new Date()) {
  const app = new Hono<Env>();

  app.on(['GET', 'POST'], '/api/auth/*', (c) => auth.handler(c.req.raw));
  app.get('/health', (c) => c.json({ ok: true }));

  // ---- signed-in user ----
  const user = app.use('/v1/*', async (c, next) => {
    if (c.req.path.startsWith('/v1/desk/') || c.req.path === '/v1/sync/state' || c.req.path === '/v1/sync/restore' || c.req.path === '/v1/sync/gym') return next();
    const s = await auth.api.getSession({ headers: c.req.raw.headers });
    if (!s) return bad(c, 401, 'signin');
    c.set('userId', s.user.id);
    return next();
  });
  void user;

  async function ownerOf(gymId: string, userId: string) {
    const r = await db.query('select 1 from gyms where id = $1 and owner_id = $2', [gymId, userId]);
    return r.rowCount === 1;
  }

  app.post('/v1/gyms', async (c) => {
    const b = await c.req.json<{ code: string; name: string }>();
    const id = uuid();
    const me = c.get('userId');
    try {
      await tx(db, async (q) => {
        await q.query('insert into gyms(id, code, name, owner_id) values ($1,$2,$3,$4)', [id, b.code, b.name, me]);
        await q.query('insert into gym_secrets(gym_id) values ($1)', [id]);
        await q.query("insert into memberships(id, gym_id, user_id, role, approved) values ($1,$2,$3,'owner',true)", [uuid(), id, me]);
      });
    } catch (e: any) {
      if (e.code === '23505') return bad(c, 409, 'code_taken');
      if (e.code === '23514') return bad(c, 400, 'invalid');
      throw e;
    }
    return c.json({ id, code: b.code, name: b.name }, 201);
  });

  app.put('/v1/gyms/:id/desk-password', async (c) => {
    const gym = c.req.param('id');
    if (!(await ownerOf(gym, c.get('userId')))) return bad(c, 403, 'owner_only');
    const { password } = await c.req.json<{ password: string }>();
    if (typeof password !== 'string' || password.length < 6) return bad(c, 400, 'password_short');
    await db.query('update gym_secrets set desk_password_hash = $2, desk_fails = 0, desk_locked_until = null where gym_id = $1', [gym, await hashPassword(password)]);
    // A new password signs out every desk device.
    await db.query('delete from desk_sessions where gym_id = $1', [gym]);
    return c.json({ ok: true });
  });

  app.post('/v1/gyms/:code/join', async (c) => {
    const g = await db.query('select id from gyms where code = $1', [c.req.param('code').toUpperCase()]);
    if (!g.rowCount) return bad(c, 404, 'no_gym');
    const id = uuid();
    const r = await db.query(
      "insert into memberships(id, gym_id, user_id, role) values ($1,$2,$3,'member') on conflict (gym_id, user_id) do nothing returning id",
      [id, g.rows[0].id, c.get('userId')],
    );
    return c.json({ membershipId: r.rows[0]?.id ?? null, gymId: g.rows[0].id }, r.rowCount ? 201 : 200);
  });

  app.post('/v1/gyms/:id/members/:mid/approve', async (c) => {
    const gym = c.req.param('id');
    if (!(await ownerOf(gym, c.get('userId')))) return bad(c, 403, 'owner_only');
    const r = await db.query('update memberships set approved = true where id = $1 and gym_id = $2', [c.req.param('mid'), gym]);
    return r.rowCount ? c.json({ ok: true }) : bad(c, 404, 'no_member');
  });

  // Money: the Idempotency-Key header makes a retried tap a no-op.
  app.post('/v1/gyms/:id/payments', async (c) => {
    const gym = c.req.param('id');
    const me = c.get('userId');
    if (!(await ownerOf(gym, me))) return bad(c, 403, 'owner_only');
    const key = c.req.header('Idempotency-Key');
    if (!key || key.length < 8 || key.length > 80) return bad(c, 400, 'idempotency_key');
    const b = await c.req.json<{ membershipId: string; amount: number; method: string; ref?: string; plan?: string; months?: number }>();
    const months = b.months ?? 0;
    if (!Number.isInteger(months) || months < 0 || months > 24) return bad(c, 400, 'months');
    return tx(db, async (q) => {
      const hit = await q.query('select id, amount from payments where gym_id = $1 and idempotency_key = $2', [gym, key]);
      if (hit.rowCount) return c.json({ id: hit.rows[0].id, replay: true });
      const m = await q.query('select due from memberships where id = $1 and gym_id = $2 for update', [b.membershipId, gym]);
      if (!m.rowCount) return bad(c, 404, 'no_member');
      const id = uuid();
      try {
        await q.query(
          'insert into payments(id, gym_id, membership_id, amount, method, ref, plan, idempotency_key, recorded_by, at) values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)',
          [id, gym, b.membershipId, b.amount, b.method, b.ref ?? '', b.plan ?? null, key, me, now()],
        );
      } catch (e: any) {
        if (e.code === '23514' || e.code === '22P02') return bad(c, 400, 'invalid');
        throw e;
      }
      if (months > 0) {
        // Extend from the later of today and the current due date.
        await q.query(
          "update memberships set due = (greatest(coalesce(due, $2::date), $2::date) + make_interval(months => $3))::date, plan = coalesce($4, plan) where id = $1",
          [b.membershipId, istDay(now()), months, b.plan ?? null],
        );
      }
      await q.query("insert into audit_log(gym_id, actor, action, detail) values ($1,$2,'payment',$3)", [gym, me, { id, amount: b.amount }]);
      return c.json({ id, replay: false }, 201);
    });
  });

  // Check-in: member scans the desk QR or types the 6 digits.
  app.post('/v1/checkin', async (c) => {
    const b = await c.req.json<{ scanned?: string; gymId?: string; short?: string }>();
    const at = now();
    let code;
    if (b.scanned) {
      const m = /^gymgen:in:([0-9a-f-]{36}):([0-9a-f-]{36})$/.exec(b.scanned);
      if (!m) return c.json({ result: 'notOurs' });
      code = (await db.query('select gym_id, expires_at from desk_codes where id = $1 and gym_id = $2', [m[2], m[1]])).rows[0];
      if (!code) return c.json({ result: 'forged' });
    } else if (b.gymId && b.short) {
      code = (await db.query('select gym_id, expires_at from desk_codes where gym_id = $1 and short_code = $2 order by expires_at desc limit 1', [b.gymId, b.short])).rows[0];
      if (!code) return c.json({ result: 'forged' });
    } else return bad(c, 400, 'no_code');
    if (new Date(code.expires_at) <= at) return c.json({ result: 'old' });

    const m = (
      await db.query(
        "select m.id, m.gym_id, m.approved, m.due, m.frozen_until, g.grace_days, g.off_days from memberships m join gyms g on g.id = m.gym_id where m.user_id = $1 and m.role = 'member' and m.approved",
        [c.get('userId')],
      )
    ).rows;
    const here = m.find((r) => r.gym_id === code.gym_id);
    if (!here) return c.json({ result: m.length ? 'otherGym' : 'notMember' });
    if (here.off_days.includes(istWeekday(at))) return c.json({ result: 'closed' });
    const today = istDay(at);
    if (here.frozen_until && istDay(new Date(here.frozen_until)) >= today) return c.json({ result: 'lapsed' });
    if (here.due) {
      const last = new Date(here.due);
      last.setUTCDate(last.getUTCDate() + here.grace_days);
      if (last.toISOString().slice(0, 10) < today) return c.json({ result: 'lapsed' });
    }
    const r = await db.query('insert into visits(id, membership_id, at, day) values ($1,$2,$3,$4) on conflict (membership_id, day) do nothing', [uuid(), here.id, at, today]);
    return c.json({ result: r.rowCount ? 'done' : 'already' });
  });

  // ---- locked desk mode (front-desk phone or tablet) ----
  app.post('/v1/desk/login', async (c) => {
    const b = await c.req.json<{ gymCode: string; password: string; label?: string }>();
    const g = (
      await db.query('select g.id, g.name, s.desk_password_hash, s.desk_fails, s.desk_locked_until from gyms g join gym_secrets s on s.gym_id = g.id where g.code = $1', [
        String(b.gymCode ?? '').toUpperCase(),
      ])
    ).rows[0];
    if (!g) return bad(c, 401, 'wrong');
    if (g.desk_locked_until && new Date(g.desk_locked_until) > now()) return bad(c, 423, 'locked');
    if (!g.desk_password_hash) return bad(c, 409, 'no_password');
    if (!(await checkPassword(String(b.password ?? ''), g.desk_password_hash))) {
      const fails = g.desk_fails + 1;
      const lock = fails >= MAX_FAILS ? new Date(now().getTime() + LOCK_MIN * 60_000) : null;
      await db.query('update gym_secrets set desk_fails = $2, desk_locked_until = $3 where gym_id = $1', [g.id, lock ? 0 : fails, lock]);
      return bad(c, lock ? 423 : 401, lock ? 'locked' : 'wrong');
    }
    await db.query('update gym_secrets set desk_fails = 0 where gym_id = $1', [g.id]);
    const token = newToken();
    const exp = new Date(now().getTime() + DESK_SESSION_DAYS * 86_400_000);
    await db.query('insert into desk_sessions(token_hash, gym_id, label, expires_at) values ($1,$2,$3,$4)', [sha256(token), g.id, b.label ?? 'Front desk', exp]);
    return c.json({ token, gymId: g.id, gymName: g.name, expiresAt: exp.toISOString() });
  });

  app.use('/v1/desk/session/*', async (c, next) => {
    const t = (c.req.header('Authorization') ?? '').replace(/^Desk /, '');
    const s = (await db.query('select gym_id, expires_at from desk_sessions where token_hash = $1', [sha256(t)])).rows[0];
    if (!s || new Date(s.expires_at) <= now()) return bad(c, 401, 'desk_signin');
    c.set('deskGym', s.gym_id);
    return next();
  });

  // Same code for 6 hours; a fresh one once it lapses.
  app.post('/v1/desk/session/code', async (c) => {
    const gym = c.get('deskGym');
    const at = now();
    const live = (await db.query('select id, short_code, expires_at from desk_codes where gym_id = $1 and expires_at > $2 order by expires_at desc limit 1', [gym, at])).rows[0];
    const row =
      live ??
      (
        await db.query('insert into desk_codes(id, gym_id, short_code, issued_at, expires_at) values ($1,$2,$3,$4,$5) returning id, short_code, expires_at', [
          uuid(),
          gym,
          sixDigits(),
          at,
          new Date(at.getTime() + CODE_TTL_H * 3_600_000),
        ])
      ).rows[0];
    return c.json({ qr: `gymgen:in:${gym}:${row.id}`, short: row.short_code, expiresAt: new Date(row.expires_at).toISOString() });
  });

  // Leaving desk mode needs the desk password again.
  app.post('/v1/desk/session/unlock', async (c) => {
    const { password, keep } = await c.req.json<{ password: string; keep?: boolean }>();
    const h = (await db.query('select desk_password_hash from gym_secrets where gym_id = $1', [c.get('deskGym')])).rows[0];
    if (!(await checkPassword(String(password ?? ''), h?.desk_password_hash ?? null))) return bad(c, 401, 'wrong');
    // keep: unpin the device but stay signed in, so the desk can be locked again without the gym code.
    if (keep === true) return c.json({ ok: true });
    await db.query('delete from desk_sessions where token_hash = $1', [sha256((c.req.header('Authorization') ?? '').replace(/^Desk /, ''))]);
    return c.json({ ok: true });
  });

  // Explicit sign-out of a desk device session.
  app.post('/v1/desk/session/end', async (c) => {
    await db.query('delete from desk_sessions where token_hash = $1', [sha256((c.req.header('Authorization') ?? '').replace(/^Desk /, ''))]);
    return c.json({ ok: true });
  });

  // ---- device sync: whole app state, trust-on-first-use device key ----
  app.post('/v1/sync/state', async (c) => {
    const b = (await c.req.json().catch(() => null)) as { device?: unknown; key?: unknown; state?: unknown; action?: unknown } | null;
    const id = b?.device, key = b?.key, state = b?.state;
    if (typeof id !== 'string' || id.length < 8 || id.length > 64 || typeof key !== 'string' || key.length < 16 || !state || typeof state !== 'object' || Array.isArray(state)) return bad(c, 400, 'body');
    const action = typeof b!.action === 'string' ? (b!.action as string).slice(0, 80) : null;
    const hash = sha256(key);
    return tx(db, async (q) => {
      const cur = await q.query('select key_hash, state = $2::jsonb as same from device_state where device_id = $1 for update', [id, JSON.stringify(state)]);
      if (cur.rows[0] && cur.rows[0].key_hash !== hash) return bad(c, 403, 'key');
      if (cur.rows[0]?.same) return c.json({ ok: true, changed: false });
      // A wiped or fresh install must not erase this device's synced gyms and people.
      const empty = (s: Record<string, unknown>) => !(Array.isArray(s.people) && s.people.length) && !(Array.isArray(s.gyms) && s.gyms.length);
      if (cur.rows[0] && empty(state as Record<string, unknown>)) {
        const had = await q.query(`select jsonb_array_length(coalesce(state->'people','[]'::jsonb)) + jsonb_array_length(coalesce(state->'gyms','[]'::jsonb)) as n from device_state where device_id = $1`, [id]);
        if (had.rows[0].n > 0) return c.json({ ok: true, changed: false });
      }
      await q.query(`insert into device_state (device_id, key_hash, state, action) values ($1, $2, $3, $4)
        on conflict (device_id) do update set state = excluded.state, action = excluded.action, updated_at = now()`, [id, hash, JSON.stringify(state), action]);
      await q.query('insert into device_events (device_id, action) values ($1, $2)', [id, action]);
      await q.query('delete from device_events where device_id = $1 and id not in (select id from device_events where device_id = $1 order by id desc limit 500)', [id]);
      return c.json({ ok: true, changed: true });
    });
  });

  // Restore: the newest synced state that holds this phone number, so any
  // device can sign in and continue with cloud data. TODO: gate behind a phone OTP.
  app.post('/v1/sync/restore', async (c) => {
    const b = (await c.req.json().catch(() => null)) as { phone?: unknown } | null;
    const phone = typeof b?.phone === 'string' ? b.phone.replace(/\D/g, '').slice(-10) : '';
    if (!/^[6-9]\d{9}$/.test(phone)) return bad(c, 400, 'phone');
    const state = await merged(db);
    const has = (state.people as { phone?: unknown }[] | undefined)?.some((p) => String(p.phone ?? '').replace(/\D/g, '').slice(-10) === phone);
    if (!has) return bad(c, 404, 'none');
    return c.json({ ok: true, state });
  });

  // A fresh install has no gyms yet: find the newest synced state holding this gym code.
  app.post('/v1/sync/gym', async (c) => {
    const b = (await c.req.json().catch(() => null)) as { code?: unknown } | null;
    const code = typeof b?.code === 'string' ? b.code.trim().toUpperCase() : '';
    if (!/^[A-Z0-9-]{3,16}$/.test(code)) return bad(c, 400, 'code');
    const state = await merged(db);
    const has = (state.gyms as { code?: unknown }[] | undefined)?.some((g) => String(g.code ?? '').toUpperCase() === code);
    if (!has) return bad(c, 404, 'none');
    return c.json({ ok: true, state });
  });

  return app;
}

/** One shared world from every device's synced state: lists merge by item id
 * (newest device wins per item), plain values come from the newest device. */
async function merged(db: { query: (sql: string) => Promise<{ rows: { state: Record<string, unknown> }[] }> }) {
  const r = await db.query('select state from device_state order by updated_at asc');
  const out: Record<string, unknown> = {};
  for (const { state } of r.rows) {
    for (const [k, v] of Object.entries(state)) {
      const prev = out[k];
      if (!Array.isArray(v) || !Array.isArray(prev)) { out[k] = v; continue; }
      const key = (x: unknown) => (x && typeof x === 'object' && 'id' in x ? `id:${(x as { id: unknown }).id}` : `v:${JSON.stringify(x)}`);
      const m = new Map(prev.map((x) => [key(x), x]));
      for (const x of v) m.set(key(x), x);
      out[k] = [...m.values()];
    }
  }
  return out;
}
