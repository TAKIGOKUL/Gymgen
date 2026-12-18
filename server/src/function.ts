// Entry for Neon Functions: same app as index.ts, exported instead of listening on a port.
import { attachDatabasePool } from '@neon/functions';
import { makePool } from './db.ts';
import { makeAuth } from './auth.ts';
import { makeApp } from './app.ts';

const env = process.env;
if (!env.DATABASE_URL) throw new Error('DATABASE_URL missing');
const db = makePool(env.DATABASE_URL);
attachDatabasePool(db);
// Migrations run from the local server (npm start); the bundle has no migrations folder.
const app = makeApp(db, makeAuth(db, env));
app.get('/', (c) => c.html('<!doctype html><title>GymGen</title><body style="background:#000;color:#fff;font:16px monospace;display:grid;place-items:center;height:100vh;margin:0"><div>GymGen server · online ●</div>'));
export default app;
