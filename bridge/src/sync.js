import { all, get, run } from "./db.js";
import { nowISO } from "./config.js";
import { normalizeDate, normalizeItem, workspaceIsActive } from "./mirror.js";
import { sha256 } from "./crypto.js";

const SESSION_TTL_MS = 60 * 60_000;
const RESULT_TTL_MS = 24 * 60 * 60_000;
const MAX_SESSION_ITEMS = 5_000;
const MAX_SESSION_BYTES = 128 * 1024 * 1024;
const MAX_SESSIONS_PER_WORKSPACE = 4;
const MAX_SESSIONS_TOTAL = 32;
const MAX_BATCH_ITEMS = 500;
const MAX_BATCH_DELETIONS = 500;
const MAX_BATCH_BYTES = 2 * 1024 * 1024;
const MAX_BATCHES = 1_000;

export function startSyncSession(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  if (!/^[A-Za-z0-9._:-]{1,120}$/.test(syncID)) throw new Error("invalid-sync-id");
  const requestedBatches = Number(body?.totalBatches);
  const totalBatches = Number.isInteger(requestedBatches) ? requestedBatches : 1;
  if (totalBatches < 1 || totalBatches > MAX_BATCHES) throw new Error("invalid-total-batches");
  const policyRevision = Math.max(0, Math.trunc(Number(body?.sharePolicy?.revision) || 0));
  const syncedAt = normalizeDate(body?.syncedAt) || nowISO();
  const expiresAt = normalizeDate(body?.expiresAt);
  const mode = body?.mode == null ? "full" : String(body.mode);
  if (!["full", "delta"].includes(mode)) throw new Error("invalid-sync-mode");
  const baseGeneration = Math.trunc(Number(body?.baseGeneration) || 0);
  if (!Number.isInteger(baseGeneration) || baseGeneration < 0) throw new Error("invalid-base-generation");
  cleanupExpired(db);
  if (get(db, "SELECT sync_id FROM mirror_sync_results WHERE sync_id=? AND workspace_id=?", syncID, workspaceId)) {
    throw new Error("sync-already-finalized");
  }
  const existing = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (existing) {
    if (existing.workspace_id !== workspaceId) throw new Error("sync-conflict");
    if (Number(existing.total_batches) !== totalBatches ||
        Number(existing.policy_revision) !== policyRevision ||
        (existing.mode || "full") !== mode ||
        Number(existing.base_generation || 0) !== baseGeneration ||
        existing.synced_at !== syncedAt ||
        (existing.expires_at || "") !== (expiresAt || "")) {
      throw new Error("sync-conflict");
    }
    return { ...sessionState(db, existing), resumed: true };
  }
  if (mode === "delta") {
    const meta = get(db, "SELECT * FROM mirror_meta WHERE workspace_id=?", workspaceId);
    if (!meta || !workspaceIsActive(db, workspaceId) ||
        Number(meta.policy_revision) !== policyRevision ||
        Number(meta.mirror_generation) !== baseGeneration) {
      throw new Error("delta-base-mismatch");
    }
  }
  if (body?.supersede === true) {
    for (const row of all(db, "SELECT sync_id FROM mirror_sync_sessions WHERE workspace_id=?", workspaceId)) {
      deleteSession(db, row.sync_id);
    }
  }
  const activeForWorkspace = Number(get(db,
    "SELECT COUNT(*) AS count FROM mirror_sync_sessions WHERE workspace_id=?", workspaceId)?.count || 0);
  if (activeForWorkspace >= MAX_SESSIONS_PER_WORKSPACE) throw new Error("too-many-sync-sessions");
  const activeTotal = Number(get(db, "SELECT COUNT(*) AS count FROM mirror_sync_sessions")?.count || 0);
  if (activeTotal >= MAX_SESSIONS_TOTAL) throw new Error("too-many-sync-sessions");
  const maxGenerations = get(db, `SELECT
      (SELECT COALESCE(MAX(generation),0) FROM mirror_sync_sessions) AS sessions,
      (SELECT COALESCE(MAX(session_generation),0) FROM mirror_sync_results) AS results`);
  const generation = Math.max(Number(maxGenerations?.sessions || 0),
    Number(maxGenerations?.results || 0)) + 1;
  run(db, `INSERT INTO mirror_sync_sessions
    (sync_id,workspace_id,policy_revision,synced_at,expires_at,total_batches,item_count,byte_count,generation,mode,base_generation,created_at,updated_at)
    VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    syncID, workspaceId, policyRevision, syncedAt, expiresAt, totalBatches, 0, 0, generation, mode, baseGeneration, nowISO(), nowISO());
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  return { ...sessionState(db, session), resumed: false };
}

export function syncSessionStatus(db, workspaceId, syncIDValue) {
  const syncID = String(syncIDValue || "").trim();
  if (!/^[A-Za-z0-9._:-]{1,120}$/.test(syncID)) throw new Error("invalid-sync-id");
  cleanupExpired(db);
  const result = get(db, "SELECT * FROM mirror_sync_results WHERE sync_id=? AND workspace_id=?", syncID, workspaceId);
  if (result) {
    return { syncID, finalized: true, result: resultView(result, true) };
  }
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (!session || session.workspace_id !== workspaceId) throw new Error("sync-not-found");
  return { syncID, finalized: false, ...sessionState(db, session) };
}

export function stageSyncBatch(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (!session || session.workspace_id !== workspaceId) throw new Error("sync-not-found");
  if (isExpired(session)) {
    deleteSession(db, syncID);
    throw new Error("sync-expired");
  }
  const sequence = Number(body?.sequence);
  if (!Number.isInteger(sequence) || sequence < 0 || sequence >= Number(session.total_batches)) {
    throw new Error("invalid-sequence");
  }
  if (!Array.isArray(body?.items ?? [])) throw new Error("invalid-items");
  const rawItems = body?.items ?? [];
  if (rawItems.length > MAX_BATCH_ITEMS) throw new Error("too-many-items");
  if (!Array.isArray(body?.deletedIDs ?? [])) throw new Error("invalid-deleted-ids");
  const rawDeletedIDs = body?.deletedIDs ?? [];
  if (rawDeletedIDs.length > MAX_BATCH_DELETIONS) throw new Error("too-many-deletions");
  const items = rawItems.map(item => normalizeItem(item, session.synced_at));
  const itemIDs = new Set();
  for (const item of items) {
    if (itemIDs.has(item.itemID)) throw new Error("duplicate-item");
    itemIDs.add(item.itemID);
  }
  const deletedIDs = rawDeletedIDs.map(value => String(value).trim());
  if (deletedIDs.some(value => !value || value.length > 120)) throw new Error("invalid-deleted-id");
  if (new Set(deletedIDs).size !== deletedIDs.length) throw new Error("invalid-deleted-id");
  const encodedItems = JSON.stringify({ items, deletedIDs });
  if (Buffer.byteLength(encodedItems, "utf8") > MAX_BATCH_BYTES) {
    throw new Error("snapshot-too-large");
  }
  const payloadHash = sha256(JSON.stringify({ sequence, items, deletedIDs }));
  const existing = get(db, "SELECT payload_hash FROM mirror_sync_batches WHERE sync_id=? AND sequence=?", syncID, sequence);
  if (existing) {
    if (existing.payload_hash === payloadHash) {
      const received = get(db, "SELECT COUNT(*) AS count FROM mirror_sync_batches WHERE sync_id=?", syncID);
      return {
        syncID,
        received: Number(received?.count || 0),
        total: Number(session.total_batches),
        receivedSequences: receivedSequences(db, syncID),
        idempotent: true
      };
    }
    throw new Error("batch-conflict");
  }
  db.exec("BEGIN IMMEDIATE");
  try {
    run(db, "INSERT INTO mirror_sync_batches(sync_id,sequence,payload_hash,received_at) VALUES(?,?,?,?)",
      syncID, sequence, payloadHash, nowISO());
    for (const item of items) {
      const serialized = JSON.stringify(item);
      const prior = get(db, "SELECT sequence,item_json FROM mirror_sync_items WHERE sync_id=? AND item_id=?", syncID, item.itemID);
      if (prior) {
        if (Number(prior.sequence) !== sequence && prior.item_json !== serialized) throw new Error("item-conflict");
        if (Number(prior.sequence) !== sequence) continue;
      }
      run(db, `INSERT INTO mirror_sync_items
        (sync_id,item_id,sequence,kind,project_id,record_id,title,body,revision,updated_at,deleted,payload_json,item_json)
        VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)
        ON CONFLICT(sync_id,item_id) DO UPDATE SET
          sequence=excluded.sequence, kind=excluded.kind, project_id=excluded.project_id,
          record_id=excluded.record_id, title=excluded.title, body=excluded.body,
          revision=excluded.revision, updated_at=excluded.updated_at, deleted=excluded.deleted,
          payload_json=excluded.payload_json, item_json=excluded.item_json`,
        syncID, item.itemID, sequence, item.kind, item.projectID, item.recordID,
        item.title, item.body, item.revision, item.updatedAt, item.deleted ? 1 : 0,
        JSON.stringify(item.payload), serialized);
    }
    for (const itemID of deletedIDs) {
      run(db, "INSERT INTO mirror_sync_deletions(sync_id,item_id) VALUES(?,?) ON CONFLICT DO NOTHING",
        syncID, itemID);
    }
    const totals = get(db, `SELECT COUNT(*) AS count,
        COALESCE(SUM(CAST(length(CAST(item_json AS BLOB)) AS INTEGER)),0) AS bytes
      FROM mirror_sync_items WHERE sync_id=?`, syncID);
    if (Number(totals?.count || 0) > MAX_SESSION_ITEMS || Number(totals?.bytes || 0) > MAX_SESSION_BYTES) {
      throw new Error("sync-too-large");
    }
    run(db, "UPDATE mirror_sync_sessions SET item_count=?, byte_count=?, updated_at=? WHERE sync_id=?",
      Number(totals?.count || 0), Number(totals?.bytes || 0), nowISO(), syncID);
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  const received = get(db, "SELECT COUNT(*) AS count FROM mirror_sync_batches WHERE sync_id=?", syncID);
  return {
    syncID,
    received: Number(received?.count || 0),
    total: Number(session.total_batches),
    receivedSequences: receivedSequences(db, syncID)
  };
}

export function finalizeSyncSession(db, workspaceId, body = {}) {
  const syncID = String(body?.syncID || "").trim();
  cleanupExpired(db);
  const prior = get(db, "SELECT * FROM mirror_sync_results WHERE sync_id=? AND workspace_id=?", syncID, workspaceId);
  if (prior) return resultView(prior, true);
  const session = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
  if (!session || session.workspace_id !== workspaceId) throw new Error("sync-not-found");
  if (isExpired(session)) {
    deleteSession(db, syncID);
    throw new Error("sync-expired");
  }
  const received = get(db, "SELECT COUNT(*) AS count FROM mirror_sync_batches WHERE sync_id=?", syncID);
  if (Number(received?.count || 0) < Number(session.total_batches)) throw new Error("sync-incomplete");
  if (Number(session.item_count) > MAX_SESSION_ITEMS || Number(session.byte_count) > MAX_SESSION_BYTES) {
    throw new Error("sync-too-large");
  }

  let result;
  db.exec("BEGIN IMMEDIATE");
  try {
    const liveSession = get(db, "SELECT * FROM mirror_sync_sessions WHERE sync_id=?", syncID);
    if (!liveSession || liveSession.workspace_id !== workspaceId) throw new Error("sync-not-found");
    const meta = get(db, "SELECT * FROM mirror_meta WHERE workspace_id=?", workspaceId);
    const currentRevision = Number(meta?.policy_revision || 0);
    if ((liveSession.mode || "full") === "delta") {
      if (!meta || !workspaceIsActive(db, workspaceId) ||
          Number(meta.policy_revision) !== Number(liveSession.policy_revision) ||
          Number(meta.mirror_generation) !== Number(liveSession.base_generation)) {
        throw new Error("delta-base-mismatch");
      }
    } else {
      if (meta && Number(liveSession.policy_revision) < currentRevision) throw new Error("stale-share-policy");
      if (meta && Number(meta.sharing_enabled) === 0 &&
          Number(liveSession.policy_revision) <= currentRevision) {
        throw new Error("sharing-disabled");
      }
    }
    const latest = get(db, `SELECT session_generation FROM mirror_sync_results
      WHERE workspace_id=? ORDER BY session_generation DESC, created_at DESC LIMIT 1`, workspaceId);
    if (latest && Number(latest.session_generation) > Number(liveSession.generation)) {
      throw new Error("stale-sync-session");
    }
    const syncedAt = liveSession.synced_at;
    const now = nowISO();
    const beforeActive = Number(get(db,
      "SELECT COUNT(*) AS count FROM mirror_items WHERE workspace_id=? AND deleted_at IS NULL",
      workspaceId)?.count || 0);
    const explicitActive = Number(get(db, `SELECT COUNT(*) AS count FROM mirror_items
      WHERE workspace_id=? AND deleted_at IS NULL AND item_id IN
        (SELECT item_id FROM mirror_sync_deletions WHERE sync_id=?)`, workspaceId, syncID)?.count || 0);
    const stagedDeletedActive = Number(get(db, `SELECT COUNT(*) AS count FROM mirror_items m
      JOIN mirror_sync_items s ON s.item_id=m.item_id
      WHERE s.sync_id=? AND m.workspace_id=? AND s.deleted=1 AND m.deleted_at IS NULL`,
      syncID, workspaceId)?.count || 0);
    const missing = get(db, `SELECT COUNT(*) AS count FROM mirror_items m
      WHERE m.workspace_id=? AND m.deleted_at IS NULL
      AND NOT EXISTS (SELECT 1 FROM mirror_sync_items s WHERE s.sync_id=? AND s.item_id=m.item_id)
      AND NOT EXISTS (SELECT 1 FROM mirror_sync_deletions d WHERE d.sync_id=? AND d.item_id=m.item_id)`,
      workspaceId, syncID, syncID);
    const missingCount = Number(missing?.count || 0);

    // Apply directly from the staging table inside one transaction; no JSON
    // snapshot is reconstructed or passed through the legacy 500-item API.
    run(db, `INSERT INTO mirror_items
      (workspace_id,item_id,kind,project_id,record_id,title,body,revision,updated_at,deleted_at,payload_json)
      SELECT ?, item_id, kind, project_id, record_id, title, body, revision, updated_at,
        CASE WHEN deleted=1 THEN ? ELSE NULL END, payload_json
      FROM mirror_sync_items WHERE sync_id=? AND true
      ON CONFLICT(workspace_id,item_id) DO UPDATE SET
        kind=excluded.kind, project_id=excluded.project_id, record_id=excluded.record_id,
        title=excluded.title, body=excluded.body, revision=excluded.revision,
        updated_at=excluded.updated_at, deleted_at=excluded.deleted_at,
        payload_json=excluded.payload_json`,
      workspaceId, now, syncID);
    run(db, `UPDATE mirror_items SET deleted_at=?, updated_at=?
      WHERE workspace_id=? AND deleted_at IS NULL AND item_id IN
        (SELECT item_id FROM mirror_sync_deletions WHERE sync_id=?)`,
      now, syncedAt, workspaceId, syncID);
    if ((liveSession.mode || "full") === "full") {
      run(db, `UPDATE mirror_items SET deleted_at=?, updated_at=?
        WHERE workspace_id=? AND deleted_at IS NULL
        AND NOT EXISTS (SELECT 1 FROM mirror_sync_items s WHERE s.sync_id=? AND s.item_id=mirror_items.item_id)
        AND NOT EXISTS (SELECT 1 FROM mirror_sync_deletions d WHERE d.sync_id=? AND d.item_id=mirror_items.item_id)`,
        now, syncedAt, workspaceId, syncID, syncID);
    }
    const policyRevision = Math.max(Number(liveSession.policy_revision), currentRevision);
    run(db, `INSERT INTO mirror_meta(workspace_id,last_synced_at,expires_at,sharing_enabled,policy_revision,disabled_at,mirror_generation)
      VALUES(?,?,?,1,?,NULL,?)
      ON CONFLICT(workspace_id) DO UPDATE SET last_synced_at=excluded.last_synced_at,
        expires_at=excluded.expires_at, sharing_enabled=1,
        policy_revision=excluded.policy_revision, disabled_at=NULL,
        mirror_generation=excluded.mirror_generation`,
      workspaceId, syncedAt, liveSession.expires_at, policyRevision, liveSession.generation);
    const accepted = Number(liveSession.item_count || 0);
    const deleted = explicitActive + stagedDeletedActive +
      ((liveSession.mode || "full") === "full" ? missingCount : 0);
    run(db, `INSERT INTO mirror_sync_results
      (sync_id,workspace_id,accepted,deleted,synced_at,expires_at,policy_revision,session_generation,created_at)
      VALUES(?,?,?,?,?,?,?,?,?)`,
      syncID, workspaceId, accepted, deleted, syncedAt, liveSession.expires_at,
      policyRevision, liveSession.generation, now);
    deleteSession(db, syncID);
    const afterActive = Number(get(db,
      "SELECT COUNT(*) AS count FROM mirror_items WHERE workspace_id=? AND deleted_at IS NULL",
      workspaceId)?.count || 0);
    result = {
      syncID,
      workspaceID: workspaceId,
      syncedAt,
      expiresAt: liveSession.expires_at,
      accepted,
      deleted,
      beforeActive,
      afterActive,
      sharingEnabled: true,
      policyRevision,
      generation: Number(liveSession.generation),
      mode: liveSession.mode || "full",
      alreadyFinalized: false
    };
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  return result;
}

export function cancelSyncSessions(db, workspaceId) {
  const rows = all(db, "SELECT sync_id FROM mirror_sync_sessions WHERE workspace_id=?", workspaceId);
  for (const row of rows) deleteSession(db, row.sync_id);
}

function sessionState(db, session) {
  const sequences = receivedSequences(db, session.sync_id);
  const receivedSet = new Set(sequences);
  const missingSequences = [];
  for (let sequence = 0; sequence < Number(session.total_batches); sequence++) {
    if (!receivedSet.has(sequence)) missingSequences.push(sequence);
  }
  return {
    syncID: session.sync_id,
    totalBatches: Number(session.total_batches),
    policyRevision: Number(session.policy_revision),
    generation: Number(session.generation),
    mode: session.mode || "full",
    baseGeneration: Number(session.base_generation || 0),
    receivedSequences: sequences,
    missingSequences,
    itemCount: Number(session.item_count || 0),
    byteCount: Number(session.byte_count || 0),
    expiresAt: session.expires_at
  };
}

function receivedSequences(db, syncID) {
  return all(db, "SELECT sequence FROM mirror_sync_batches WHERE sync_id=? ORDER BY sequence", syncID)
    .map(row => Number(row.sequence));
}

function resultView(row, alreadyFinalized) {
  return {
    syncID: row.sync_id,
    workspaceID: row.workspace_id,
    syncedAt: row.synced_at,
    expiresAt: row.expires_at,
    accepted: Number(row.accepted),
    deleted: Number(row.deleted),
    sharingEnabled: true,
    policyRevision: Number(row.policy_revision || 0),
    generation: Number(row.session_generation || 0),
    alreadyFinalized
  };
}

function isExpired(session) {
  return Date.parse(session.updated_at) < Date.now() - SESSION_TTL_MS;
}

function deleteSession(db, syncID) {
  run(db, "DELETE FROM mirror_sync_items WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_deletions WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_batches WHERE sync_id=?", syncID);
  run(db, "DELETE FROM mirror_sync_sessions WHERE sync_id=?", syncID);
}

function cleanupExpired(db) {
  const sessionCutoff = new Date(Date.now() - SESSION_TTL_MS).toISOString();
  const stale = all(db, "SELECT sync_id FROM mirror_sync_sessions WHERE updated_at<?", sessionCutoff);
  for (const row of stale) deleteSession(db, row.sync_id);
  const resultCutoff = new Date(Date.now() - RESULT_TTL_MS).toISOString();
  run(db, "DELETE FROM mirror_sync_results WHERE created_at<?", resultCutoff);
}
