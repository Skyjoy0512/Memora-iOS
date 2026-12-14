import { randomPairingCode, randomToken, sha256, uuid } from "./crypto.js";
import { audit, get, run } from "./db.js";
import { nowISO } from "./config.js";

const PAIRING_TTL_MS = 5 * 60_000;

export function startPairing(db, { deviceName = "Memora", workspaceId = "personal" } = {}) {
  const workspace = String(workspaceId || "").trim();
  if (!/^[A-Za-z0-9._:-]{1,80}$/.test(workspace)) throw new Error("invalid-workspace");
  const code = randomPairingCode();
  const codeHash = sha256(code);
  const expiresAt = new Date(Date.now() + PAIRING_TTL_MS).toISOString();
  run(db, "DELETE FROM pairing_codes WHERE expires_at < ?", nowISO());
  run(db,
    "INSERT INTO pairing_codes(code_hash,expires_at,device_name,workspace_id,created_at) VALUES(?,?,?,?,?)",
    codeHash, expiresAt, String(deviceName).slice(0, 80), workspace, nowISO());
  audit(db, "pairing.started", null, "one-time code created");
  return { code, expiresAt, ttlSeconds: Math.round(PAIRING_TTL_MS / 1000) };
}

export function completePairing(db, { code, deviceName = "Memora" }) {
  if (!/^\d{8}$/.test(String(code || ""))) throw new Error("invalid-code");
  const codeHash = sha256(String(code));
  const row = get(db, "SELECT * FROM pairing_codes WHERE code_hash=?", codeHash);
  if (!row || row.used_at) throw new Error("invalid-code");
  if (Date.parse(row.expires_at) <= Date.now()) throw new Error("expired-code");
  const deviceId = uuid();
  const token = randomToken(32);
  const name = String(deviceName || row.device_name).trim().slice(0, 80) || "Memora";
  db.exec("BEGIN IMMEDIATE");
  try {
    const used = run(db, "UPDATE pairing_codes SET used_at=? WHERE code_hash=? AND used_at IS NULL", nowISO(), codeHash);
    if (Number(used.changes) !== 1) throw new Error("invalid-code");
    run(db,
      "INSERT INTO devices(id,name,token_hash,workspace_id,created_at) VALUES(?,?,?,?,?)",
      deviceId, name, sha256(token), row.workspace_id, nowISO());
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  audit(db, "pairing.completed", deviceId, name);
  return { deviceId, token, name, workspaceId: row.workspace_id };
}

export function deviceForToken(db, token) {
  if (!token || token.length < 20) return null;
  const row = get(db,
    "SELECT id,name,workspace_id,created_at,last_seen_at,revoked_at FROM devices WHERE token_hash=?",
    sha256(token));
  if (!row || row.revoked_at) return null;
  run(db, "UPDATE devices SET last_seen_at=? WHERE id=?", nowISO(), row.id);
  return row;
}

export function revokeDevice(db, deviceId) {
  run(db, "UPDATE devices SET revoked_at=? WHERE id=?", nowISO(), deviceId);
  audit(db, "device.revoked", deviceId, null);
}

export function createMCPToken(db, workspaceId, name = "local", days = 30) {
  const workspace = String(workspaceId || "").trim();
  if (!/^[A-Za-z0-9._:-]{1,80}$/.test(workspace)) throw new Error("invalid-workspace");
  const token = randomToken(32);
  const lifetime = Math.max(1, Math.min(365, Number(days) || 30));
  const expiresAt = new Date(Date.now() + lifetime * 86_400_000).toISOString();
  run(db, "INSERT INTO mcp_tokens(token_hash,workspace_id,name,created_at,expires_at) VALUES(?,?,?,?,?)",
    sha256(token), workspace, String(name).slice(0, 80), nowISO(), expiresAt);
  return { token, workspaceId: workspace, name, expiresAt };
}

export function mcpTokenIsValid(db, token) {
  if (!token || token.length < 20) return null;
  const row = get(db, "SELECT workspace_id,revoked_at,expires_at FROM mcp_tokens WHERE token_hash=?", sha256(token));
  if (!row || row.revoked_at) return null;
  if (row.expires_at && Date.parse(row.expires_at) <= Date.now()) return null;
  return row.workspace_id;
}
