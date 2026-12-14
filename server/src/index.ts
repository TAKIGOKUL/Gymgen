import { serve } from '@hono/node-server';
import { makePool } from './db.ts';
import { makeAuth } from './auth.ts';
import { makeApp } from './app.ts';
import { migrate } from './migrate.ts';

const env = process.env;
if (!env.DATABASE_URL) throw new Error('DATABASE_URL missing (see .env.example)');
const db = makePool(env.DATABASE_URL);
await migrate(db);
const app = makeApp(db, makeAuth(db, env));
serve({ fetch: app.fetch, port: Number(env.PORT ?? 8787) }, (i) => console.log(`gymgen api on :${i.port}`));
