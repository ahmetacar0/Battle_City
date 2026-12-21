import { readFile } from 'node:fs/promises';
import { mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { config } from '../config.js';

const __dirname = dirname(fileURLToPath(import.meta.url));

export const driverName = config.db.driver;

// Unified interface used across the app:
//   query(text, params) -> Promise<{ rows, rowCount }>
//   pool.end()          -> close connection(s)
//   initDb()            -> ensure schema exists
let impl;

if (driverName === 'postgres') {
  impl = await createPostgres();
} else {
  impl = await createSqlite();
}

export function query(text, params = []) {
  return impl.query(text, params);
}

export const pool = {
  query,
  end: () => impl.close(),
};

export async function initDb() {
  await impl.initSchema();
  console.log(`[db] schema ensured (${driverName})`);
}

// ---------------- PostgreSQL ----------------
async function createPostgres() {
  const pg = (await import('pg')).default;
  const { Pool } = pg;
  const pgPool = new Pool({
    connectionString: config.db.connectionString,
    ssl: config.db.ssl ? { rejectUnauthorized: false } : false,
  });
  pgPool.on('error', (err) => console.error('[db] idle client error', err));

  return {
    query: (text, params) => pgPool.query(text, params),
    close: () => pgPool.end(),
    async initSchema() {
      const sql = await readFile(join(__dirname, 'schema.sql'), 'utf8');
      await pgPool.query(sql);
    },
  };
}

// ---------------- SQLite (zero-setup dev) ----------------
async function createSqlite() {
  const Database = (await import('better-sqlite3')).default;

  const dbPath = resolve(config.db.sqlitePath);
  mkdirSync(dirname(dbPath), { recursive: true });
  const db = new Database(dbPath);
  db.pragma('journal_mode = WAL');
  db.pragma('foreign_keys = ON');

  return {
    query: async (text, params) => sqliteQuery(db, text, params),
    close: () => db.close(),
    async initSchema() {
      const sql = await readFile(join(__dirname, 'schema.sqlite.sql'), 'utf8');
      db.exec(sql);
    },
  };
}

// Translate Postgres-flavoured SQL/params to SQLite and execute.
function sqliteQuery(db, text, params) {
  const bound = [];
  let sql = text.replace(/\$(\d+)/g, (_, n) => {
    bound.push(normalizeParam(params[Number(n) - 1]));
    return '?';
  });
  sql = sql.replace(/NOW\(\)/gi, 'CURRENT_TIMESTAMP').replace(/\bILIKE\b/gi, 'LIKE');

  const returnsRows = /^\s*select/i.test(text) || /returning/i.test(text);
  const stmt = db.prepare(sql);
  if (returnsRows) {
    const rows = stmt.all(...bound);
    return { rows, rowCount: rows.length };
  }
  const info = stmt.run(...bound);
  return { rows: [], rowCount: info.changes };
}

function normalizeParam(v) {
  if (v === undefined) return null;
  if (v instanceof Date) return v.toISOString();
  if (typeof v === 'boolean') return v ? 1 : 0;
  return v;
}
