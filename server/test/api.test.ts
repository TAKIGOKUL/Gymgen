import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PGlite } from '@electric-sql/pglite';
import { PGLiteSocketServer } from '@electric-sql/pglite-socket';
import { makePool, type Db } from '../src/db.ts';
import { makeAuth } from '../src/auth.ts';
import { makeApp } from '../src/app.ts';
import { migrate } from '../src/migrate.ts';

let pg: PGlite, sock: PGLiteSocketServer, db: Db, app: ReturnType<typeof makeApp>;
let clock = new Date('2026-12-14T04:00:00Z'); // Mon 09:30 IST
const PORT = 54329;

async function call(path: string, init: { method?: string; body?: unknown; headers?: Record<string, string> } = {}) {
  const r = await app.request(path, {
    method: init.method ?? 'POST',
    headers: { 'content-type': 'application/json', origin: 'http://localhost:8787', ...init.headers },
    body: init.body === undefined ? undefined : JSON.stringify(init.body),
  });
  const text = await r.text();
  return { status: r.status, body: text ? JSON.parse(text) : null, headers: r.headers };
}

async function signUp(email: string) {
  const r = await app.request('/api/auth/sign-up/email', {
    method: 'POST',
    headers: { 'content-type': 'application/json', origin: 'http://localhost:8787' },
    body: JSON.stringify({ email, password: 'longpassword1', name: email.split('@')[0] }),
  });
  expect(r.status).toBe(200);
  const cookie = r.headers.getSetCookie().map((c) => c.split(';')[0]).join('; ');
  return { cookie };
}

let owner: { cookie: string }, member: { cookie: string };
let gymId: string, memberId: string;

beforeAll(async () => {
  pg = await PGlite.create();
  sock = new PGLiteSocketServer({ db: pg, port: PORT, host: '127.0.0.1' });
  await sock.start();
  db = makePool(`postgres://postgres@127.0.0.1:${PORT}/postgres`);
  db.options.max = 1; // PGlite serves one connection
  await migrate(db);
  const auth = makeAuth(db, { BETTER_AUTH_SECRET: 'test-secret-test-secret-test-secret', BETTER_AUTH_URL: 'http://localhost:8787' });
  app = makeApp(db, auth, () => clock);
  owner = await signUp('owner@example.com');
  member = await signUp('member@example.com');
});

afterAll(async () => {
  await db.end();
  await sock.stop();
  await pg.close();
});

describe('gym + desk mode', () => {
  it('needs sign-in', async () => {
    expect((await call('/v1/gyms', { body: { code: 'IRON', name: 'Iron' } })).status).toBe(401);
  });

  it('owner creates gym, member joins and is approved', async () => {
    const g = await call('/v1/gyms', { body: { code: 'IRON', name: 'Iron Den' }, headers: { cookie: owner.cookie } });
    expect(g.status).toBe(201);
    gymId = g.body.id;
    expect((await call('/v1/gyms', { body: { code: 'IRON', name: 'Dup' }, headers: { cookie: member.cookie } })).status).toBe(409);
    const j = await call('/v1/gyms/iron/join', { headers: { cookie: member.cookie } });
    expect(j.status).toBe(201);
    memberId = j.body.membershipId;
    expect((await call(`/v1/gyms/${gymId}/members/${memberId}/approve`, { headers: { cookie: member.cookie } })).status).toBe(403);
    expect((await call(`/v1/gyms/${gymId}/members/${memberId}/approve`, { headers: { cookie: owner.cookie } })).status).toBe(200);
  });

  it('stores the desk password hashed, never plain', async () => {
    expect((await call(`/v1/gyms/${gymId}/desk-password`, { method: 'PUT', body: { password: 'desk1234' }, headers: { cookie: member.cookie } })).status).toBe(403);
    expect((await call(`/v1/gyms/${gymId}/desk-password`, { method: 'PUT', body: { password: 'desk1234' }, headers: { cookie: owner.cookie } })).status).toBe(200);
    const h = (await db.query('select desk_password_hash from gym_secrets where gym_id = $1', [gymId])).rows[0].desk_password_hash;
    expect(h).toMatch(/^scrypt\$/);
    expect(h).not.toContain('desk1234');
  });

  let desk: string;
  it('desk login: wrong password, then right', async () => {
    expect((await call('/v1/desk/login', { body: { gymCode: 'IRON', password: 'nope' } })).status).toBe(401);
    const ok = await call('/v1/desk/login', { body: { gymCode: 'iron', password: 'desk1234' } });
    expect(ok.status).toBe(200);
    desk = ok.body.token;
  });

  let qr: string, short: string;
  it('desk code holds for 6 hours, then renews', async () => {
    const a = await call('/v1/desk/session/code', { headers: { authorization: `Desk ${desk}` } });
    expect(a.status).toBe(200);
    expect(a.body.short).toMatch(/^\d{6}$/);
    expect(new Date(a.body.expiresAt).getTime() - clock.getTime()).toBe(6 * 3600_000);
    qr = a.body.qr;
    short = a.body.short;
    clock = new Date(clock.getTime() + 90 * 60_000);
    expect((await call('/v1/desk/session/code', { headers: { authorization: `Desk ${desk}` } })).body.qr).toBe(qr);
    expect((await call('/v1/desk/session/code', { headers: { authorization: 'Desk junk' } })).status).toBe(401);
  });

  it('check-in: lapsed until paid; payment is idempotent', async () => {
    await db.query("update memberships set due = '2026-11-01' where id = $1", [memberId]);
    expect((await call('/v1/checkin', { body: { scanned: qr }, headers: { cookie: member.cookie } })).body.result).toBe('lapsed');
    const pay = { membershipId: memberId, amount: 1500, method: 'upi', plan: 'Monthly', months: 1 };
    const h = { cookie: owner.cookie, 'idempotency-key': 'pay-0001-abc' };
    const p1 = await call(`/v1/gyms/${gymId}/payments`, { body: pay, headers: h });
    const p2 = await call(`/v1/gyms/${gymId}/payments`, { body: pay, headers: h });
    expect(p1.status).toBe(201);
    expect(p2.body).toEqual({ id: p1.body.id, replay: true });
    expect((await db.query('select count(*)::int n from payments')).rows[0].n).toBe(1);
    const due = (await db.query("select to_char(due, 'YYYY-MM-DD') d from memberships where id = $1", [memberId])).rows[0].d;
    expect(due).toBe('2027-01-14');
    expect((await call(`/v1/gyms/${gymId}/payments`, { body: pay, headers: { cookie: owner.cookie } })).status).toBe(400);
  });

  it('check-in: done, already, short code, forged, old', async () => {
    const h = { cookie: member.cookie };
    expect((await call('/v1/checkin', { body: { scanned: qr }, headers: h })).body.result).toBe('done');
    expect((await call('/v1/checkin', { body: { gymId, short }, headers: h })).body.result).toBe('already');
    expect((await call('/v1/checkin', { body: { scanned: 'hello' }, headers: h })).body.result).toBe('notOurs');
    expect((await call('/v1/checkin', { body: { scanned: `gymgen:in:${gymId}:${crypto.randomUUID()}` }, headers: h })).body.result).toBe('forged');
    clock = new Date(clock.getTime() + 5 * 3600_000); // past 6h from issue
    expect((await call('/v1/checkin', { body: { scanned: qr }, headers: h })).body.result).toBe('old');
  });

  it('leaving desk mode needs the password; 5 misses lock it', async () => {
    const h = { authorization: `Desk ${desk}` };
    expect((await call('/v1/desk/session/unlock', { body: { password: 'x' }, headers: h })).status).toBe(401);
    expect((await call('/v1/desk/session/unlock', { body: { password: 'desk1234' }, headers: h })).status).toBe(200);
    expect((await call('/v1/desk/session/code', { headers: h })).status).toBe(401);

    // Explicit sign-out via /v1/desk/session/end invalidates the token.
    const d2 = await call('/v1/desk/login', { body: { gymCode: 'IRON', password: 'desk1234' } });
    expect(d2.status).toBe(200);
    const h2 = { authorization: `Desk ${d2.body.token}` };
    expect((await call('/v1/desk/session/end', { headers: h2 })).status).toBe(200);
    expect((await call('/v1/desk/session/code', { headers: h2 })).status).toBe(401);

    for (let i = 0; i < 4; i++) expect((await call('/v1/desk/login', { body: { gymCode: 'IRON', password: 'bad' } })).status).toBe(401);
    expect((await call('/v1/desk/login', { body: { gymCode: 'IRON', password: 'bad' } })).status).toBe(423);
    expect((await call('/v1/desk/login', { body: { gymCode: 'IRON', password: 'desk1234' } })).status).toBe(423);
  });
});

describe('device sync', () => {
  const body = (state: object, key = 'k'.repeat(32)) => ({ device: 'dev-12345678', key, action: 'save gym', state });
  it('stores state, exposes gyms in views, rejects wrong key', async () => {
    const st = { gyms: [{ id: 'g1', name: 'Iron', code: 'IRN1', profile: { text: { ownerPhone: '900' } } }], people: [{ id: 'p1', gym: 'g1', name: 'A', ow: true }] };
    expect((await call('/v1/sync/state', { body: body(st) })).body).toEqual({ ok: true, changed: true });
    expect((await call('/v1/sync/state', { body: body(st) })).body).toEqual({ ok: true, changed: false });
    expect((await call('/v1/sync/state', { body: body(st, 'x'.repeat(32)) })).status).toBe(403);
    const g = await db.query('select code, owner_phone from synced_gyms where device_id = $1', ['dev-12345678']);
    expect(g.rows).toEqual([{ code: 'IRN1', owner_phone: '900' }]);
    const p = await db.query('select owner from synced_people');
    expect(p.rows[0].owner).toBe(true);
    expect((await call('/v1/sync/state', { body: { device: 'x' } })).status).toBe(400);
  });
});
