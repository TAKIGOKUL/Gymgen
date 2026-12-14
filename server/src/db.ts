import pg from 'pg';

export type Db = pg.Pool;

export function makePool(url: string): Db {
  return new pg.Pool({ connectionString: url, max: 5 });
}

/** Run fn inside one transaction; rolls back on any throw. */
export async function tx<T>(db: Db, fn: (c: pg.PoolClient) => Promise<T>): Promise<T> {
  const c = await db.connect();
  try {
    await c.query('begin');
    const out = await fn(c);
    await c.query('commit');
    return out;
  } catch (e) {
    await c.query('rollback');
    throw e;
  } finally {
    c.release();
  }
}
