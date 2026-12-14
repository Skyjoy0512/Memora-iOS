import { DatabaseSync } from "node:sqlite";
import fs from "node:fs";
import path from "node:path";
import { nowISO } from "./config.js";

export function openDatabase(dbPath) {
  fs.mkdirSync(path.dirname(dbPath), { recursive: true, mode: 0o700 });
  const db = new DatabaseSync(dbPath);
  for (const suffix of ["", "-wal", "-shm"]) {
    try { fs.chmodSync(dbPath + suffix, 0o600); } catch {}
  }
  db.exec("PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA trusted_schema=OFF;");
  migrate(db);
  for (const suffix of ["", "-wal", "-shm"]) {
    try { fs.chmodSync(dbPath + suffix, 0o600); } catch {}
  }
  return db;
}

function migrate(db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS devices (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      token_hash TEXT NOT NULL UNIQUE,
      workspace_id TEXT NOT NULL,
      created_at TEXT NOT NULL,
      last_seen_at TEXT,
      revoked_at TEXT
    );
    CREATE TABLE IF NOT EXISTS pairing_codes (
      code_hash TEXT PRIMARY KEY,
      expires_at TEXT NOT NULL,
      used_at TEXT,
      device_name TEXT NOT NULL,
      workspace_id TEXT NOT NULL,
      created_at TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS jobs (
      id TEXT PRIMARY KEY,
      device_id TEXT NOT NULL,
      idempotency_key TEXT,
      status TEXT NOT NULL,
      request_json TEXT NOT NULL,
      result_json TEXT,
      error TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      expires_at TEXT,
      UNIQUE(device_id, idempotency_key)
    );
    CREATE INDEX IF NOT EXISTS jobs_queue ON jobs(status, created_at);
    CREATE TABLE IF NOT EXISTS mirror_items (
      workspace_id TEXT NOT NULL,
      item_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      project_id TEXT,
      record_id TEXT,
      title TEXT,
      body TEXT,
      revision INTEGER NOT NULL DEFAULT 0,
      updated_at TEXT NOT NULL,
      deleted_at TEXT,
      payload_json TEXT NOT NULL,
      PRIMARY KEY(workspace_id, item_id)
    );
    CREATE INDEX IF NOT EXISTS mirror_search ON mirror_items(workspace_id, kind, deleted_at);
    CREATE TABLE IF NOT EXISTS mirror_sync_sessions (
      sync_id TEXT PRIMARY KEY,
      workspace_id TEXT NOT NULL,
      policy_revision INTEGER NOT NULL,
      synced_at TEXT NOT NULL,
      expires_at TEXT,
      total_batches INTEGER NOT NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS mirror_sync_batches (
      sync_id TEXT NOT NULL,
      sequence INTEGER NOT NULL,
      received_at TEXT NOT NULL,
      PRIMARY KEY(sync_id, sequence)
    );
    CREATE TABLE IF NOT EXISTS mirror_sync_items (
      sync_id TEXT NOT NULL,
      item_id TEXT NOT NULL,
      item_json TEXT NOT NULL,
      PRIMARY KEY(sync_id, item_id)
    );
    CREATE TABLE IF NOT EXISTS mirror_sync_deletions (
      sync_id TEXT NOT NULL,
      item_id TEXT NOT NULL,
      PRIMARY KEY(sync_id, item_id)
    );
    CREATE TABLE IF NOT EXISTS mirror_meta (
      workspace_id TEXT PRIMARY KEY,
      last_synced_at TEXT NOT NULL,
      expires_at TEXT,
      sharing_enabled INTEGER NOT NULL DEFAULT 1,
      policy_revision INTEGER NOT NULL DEFAULT 0,
      disabled_at TEXT
    );
    CREATE TABLE IF NOT EXISTS mcp_tokens (
      token_hash TEXT PRIMARY KEY,
      workspace_id TEXT NOT NULL,
      name TEXT NOT NULL,
      created_at TEXT NOT NULL,
      revoked_at TEXT,
      expires_at TEXT
    );
    CREATE TABLE IF NOT EXISTS audit (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      at TEXT NOT NULL,
      event TEXT NOT NULL,
      device_id TEXT,
      detail TEXT
    );
  `);
  ensureColumn(db, "mirror_meta", "sharing_enabled", "INTEGER NOT NULL DEFAULT 1");
  ensureColumn(db, "mirror_meta", "policy_revision", "INTEGER NOT NULL DEFAULT 0");
  ensureColumn(db, "mirror_meta", "disabled_at", "TEXT");
  ensureColumn(db, "mcp_tokens", "expires_at", "TEXT");
}

function ensureColumn(db, table, column, definition) {
  const columns = db.prepare(`PRAGMA table_info(${table})`).all();
  if (!columns.some(value => value.name === column)) {
    db.exec(`ALTER TABLE ${table} ADD COLUMN ${column} ${definition}`);
  }
}

export function audit(db, event, deviceId = null, detail = null) {
  db.prepare("INSERT INTO audit(at,event,device_id,detail) VALUES(?,?,?,?)")
    .run(nowISO(), event, deviceId, detail ? String(detail).slice(0, 500) : null);
}

export function get(db, sql, ...params) {
  return db.prepare(sql).get(...params);
}

export function all(db, sql, ...params) {
  return db.prepare(sql).all(...params);
}

export function run(db, sql, ...params) {
  return db.prepare(sql).run(...params);
}
