import { all, get, run } from "./db.js";
import { nowISO } from "./config.js";
import { applySnapshot, normalizeDate, normalizeItem } from "./mirror.js";

const SESSION_TTL_MS = 60 * 60_000;

export function startSyncSession(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  if (!/^[A-Za-z0-9._:-]{1,120}$/.test(syncID)) throw new Error("invalid-sync-id");
  const totalBatches = Math.max(1, Math.min(1_000, Math.trunc(Number(body?.totalBatches) || 1)));
  const policyRevision = Math.max(0, Math.trunc(Number(body?.sharePolicy?.revision) || 0));
  const syncedAt = normalizeDate(body?.syncedAt) || nowISO();
  const expiresAt = normalizeDate(body?.expiresAt);
  cleanup(db, workspaceId);
  const existing = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (existing) {
    if (existing.workspace_id !== workspaceId) throw new Error("sync-conflict");
    if (Number(existing.total_batches) !== totalBatches ||
        Number(existing.policy_revision) !== policyRevision) throw new Error("sync-conflict");
    return { syncID, totalBatches: existing.total_batches, resumed: true };
  }
  run(db, `INSERT INTO mirror_sync_sessions
    (sync_id,workspace_id,policy_revision,synced_at,expires_at,total_batches,created_at,updated_at)
    VALUES(?,?,?,?,?,?,?,?)`,
    syncID, workspaceId, policyRevision, syncedAt, expiresAt, totalBatches, nowISO(), nowISO());
  return { syncID, totalBatches, resumed: false };
}

export function stageSyncBatch(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (!session || session.workspace_id !== workspaceId) throw new Error("sync-not-found");
  if (Date.parse(session.updated_at) < Date.now() - SESSION_TTL_MS) {
    deleteSession(db, syncID);
    throw new Error("sync-expired");
  }
  const sequence = Math.trunc(Number(body?.sequence));
  if (!Number.isInteger(sequence) || sequence < 0 || sequence >= Number(session.total_batches)) {
    throw new Error("invalid-sequence");
  }
  const rawItems = Array.isArray(body?.items) ? body.items : [];
  if (rawItems.length > 500) throw new Error("too-many-items");
  const items = rawItems.map(normalizeItem);
  if (Buffer.byteLength(JSON.stringify(items), "utf8") > 2 * 1024 * 1024) {
    throw new Error("snapshot-too-large");
  }
  const deletedIDs = Array.isArray(body?.deletedIDs) ? body.deletedIDs.slice(0, 500).map(String) : [];
  db.exec("BEGIN IMMEDIATE");
  try {
    run(db, "INSERT INTO mirror_sync_batches(sync_id,sequence,received_at) VALUES(?,?,?) ON CONFLICT DO NOTHING",
      syncID, sequence, nowISO());
    for (const item of items) {
      run(db, `INSERT INTO mirror_sync_items(sync_id,item_id,item_json) VALUES(?,?,?)
        ON CONFLICT(sync_id,item_id) DO UPDATE SET item_json=excluded.item_json`,
        syncID, item.itemID, JSON.stringify(item));
    }
    for (const itemID of deletedIDs) {
      run(db, "INSERT INTO mirror_sync_deletions(sync_id,item_id) VALUES(?,?) ON CONFLICT DO NOTHING",
        syncID, itemID);
    }
    run(db, "UPDATE mirror_sync_sessions SET updated_at=? WHERE sync_id=?", nowISO(), syncID);
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  const received = get(db, "SELECT COUNT(*) AS count FROM mirror_sync_batches WHERE sync_id=?", syncID);
  return { syncID, received: Number(received?.count || 0), total: Number(session.total_batches) };
}

export function finalizeSyncSession(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (!session || session.workspace_id !== workspaceId) throw new Error("sync-not-found");
  if (Date.parse(session.updated_at) < Date.now() - SESSION_TTL_MS) {
    deleteSession(db, syncID);
    throw new Error("sync-expired");
  }
  const received = get(db, "SELECT COUNT(*) AS count FROM mirror_sync_batches WHERE sync_id=?", syncID);
  if (Number(received?.count || 0) < Number(session.total_batches)) throw new Error("sync-incomplete");
  const items = all(db, "SELECT item_json FROM mirror_sync_items WHERE sync_id=?", syncID)
    .map(row => {
      try { return JSON.parse(row.item_json); } catch { return null; }
    })
    .filter(Boolean);
  const deletedIDs = all(db, "SELECT item_id FROM mirror_sync_deletions WHERE sync_id=?", syncID)
    .map(row => row.item_id);
  const result = applySnapshot(db, workspaceId, {
    items,
    deletedIDs,
    full: true,
    keepIDs: items.map(item => item.itemID),
    syncedAt: session.synced_at,
    expiresAt: session.expires_at,
    sharePolicy: { enabled: true, revision: Number(session.policy_revision) }
  });
  deleteSession(db, syncID);
  return result;
}

export function cancelSyncSessions(db, workspaceId) {
  const rows = all(db, "SELECT sync_id FROM mirror_sync_sessions WHERE workspace_id=?", workspaceId);
  for (const row of rows) deleteSession(db, row.sync_id);
}

function deleteSession(db, syncID) {
  run(db, "DELETE FROM mirror_sync_items WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_deletions WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_batches WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_sessions WHERE sync_id=?", syncID);
}

function cleanup(db, workspaceId) {
  const cutoff = new Date(Date.now() - SESSION_TTL_MS).toISOString();
  const stale = all(db, "SELECT sync_id FROM mirror_sync_sessions WHERE workspace_id=? AND updated_at<?",
    workspaceId, cutoff);
  for (const row of stale) deleteSession(db, row.sync_id);
}
