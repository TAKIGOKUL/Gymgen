import { readdirSync, readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { Db } from './db.ts';
import { makePool } from './db.ts';

const dir = join(dirname(fileURLToPath(import.meta.url)), '..', 'migrations');

export async function migrate(db: Db) {
  await db.query('create table if not exists _migrations (name text primary key, at timestamptz not null default now())');
  const done = new Set((await db.query('select name from _migrations')).rows.map((r) => r.name));
  for (const f of readdirSync(dir).filter((f) => f.endsWith('.sql')).sort()) {
    if (done.has(f)) continue;
    await db.query(readFileSync(join(dir, f), 'utf8'));
    await db.query('insert into _migrations(name) values ($1)', [f]);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const db = makePool(process.env.DATABASE_URL!);
  await migrate(db);
  await db.end();
  console.log('migrated');
}
