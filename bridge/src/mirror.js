import { all, get, run } from "./db.js";
import { nowISO } from "./config.js";

export const MIRROR_KINDS = new Set([
  "record", "transcript", "summary", "note", "evidence", "project", "knowledge",
  "knowledge_event", "decision", "open_question", "task", "document", "source", "person"
]);

export const MAX_MIRROR_ITEMS = 500;
export const MAX_MIRROR_BYTES = 2 * 1024 * 1024;

export function applySnapshot(db, workspaceId, body) {
  const items = Array.isArray(body?.items) ? body.items : [];
  const deletedIDs = Array.isArray(body?.deletedIDs) ? body.deletedIDs.map(String) : [];
  const keepIDs = Array.isArray(body?.keepIDs) ? body.keepIDs.slice(0, 50_000).map(String) : [];
  const syncedAt = normalizeDate(body?.syncedAt) || nowISO();
  if (items.length > MAX_MIRROR_ITEMS) throw new Error("too-many-items");
  const encoded = JSON.stringify(items);
  if (Buffer.byteLength(encoded, "utf8") > MAX_MIRROR_BYTES) throw new Error("snapshot-too-large");
  const normalized = items.map(normalizeItem);
  const deduplicated = new Map(normalized.map(item => [item.itemID, item]));
  const incomingRevision = Math.max(0, Math.trunc(Number(body?.sharePolicy?.revision) || 0));
  const wantsEnabled = body?.sharePolicy?.enabled !== false;
  let resultRevision = incomingRevision;
  db.exec("BEGIN IMMEDIATE");
  try {
    const meta = get(db, "SELECT * FROM mirror_meta WHERE workspace_id=?", workspaceId);
    const currentRevision = Number(meta?.policy_revision || 0);
    if (meta && incomingRevision < currentRevision) throw new Error("stale-share-policy");
    if (!wantsEnabled) {
      const now = nowISO();
      resultRevision = Math.max(incomingRevision, currentRevision);
      run(db, "UPDATE mirror_items SET deleted_at=?, updated_at=? WHERE workspace_id=? AND deleted_at IS NULL",
        now, now, workspaceId);
      run(db, `INSERT INTO mirror_meta(workspace_id,last_synced_at,expires_at,sharing_enabled,policy_revision,disabled_at,mirror_generation)
        VALUES(?,?,?,0,?,?,0)
        ON CONFLICT(workspace_id) DO UPDATE SET last_synced_at=excluded.last_synced_at,
          expires_at=excluded.expires_at, sharing_enabled=0,
          policy_revision=excluded.policy_revision, disabled_at=excluded.disabled_at,
          mirror_generation=0`,
        workspaceId, syncedAt, syncedAt, resultRevision, now);
      db.exec("COMMIT");
      return {
        workspaceID: workspaceId, syncedAt, expiresAt: syncedAt,
        accepted: 0, deleted: deletedIDs.length,
        sharingEnabled: false, policyRevision: resultRevision
      };
    }
    if (meta && Number(meta.sharing_enabled) === 0) {
      if (body?.sharePolicy?.enabled !== true) throw new Error("sharing-disabled");
      if (incomingRevision <= currentRevision) throw new Error("stale-share-policy");
    }
    for (const item of deduplicated.values()) {
      run(db, `INSERT INTO mirror_items
        (workspace_id,item_id,kind,project_id,record_id,title,body,revision,updated_at,deleted_at,payload_json)
        VALUES(?,?,?,?,?,?,?,?,?,?,?)
        ON CONFLICT(workspace_id,item_id) DO UPDATE SET
          kind=excluded.kind, project_id=excluded.project_id, record_id=excluded.record_id,
          title=excluded.title, body=excluded.body, revision=excluded.revision,
          updated_at=excluded.updated_at, deleted_at=excluded.deleted_at,
          payload_json=excluded.payload_json
        WHERE excluded.revision >= mirror_items.revision`,
        workspaceId, item.itemID, item.kind, item.projectID, item.recordID, item.title,
        item.body, item.revision, item.updatedAt, item.deleted ? nowISO() : null,
        JSON.stringify(item.payload));
    }
    for (const id of deletedIDs.slice(0, MAX_MIRROR_ITEMS)) {
      run(db, "UPDATE mirror_items SET deleted_at=?, updated_at=? WHERE workspace_id=? AND item_id=?",
        nowISO(), syncedAt, workspaceId, id);
    }
    if (body?.full === true) {
      const keep = new Set([...deduplicated.keys(), ...deletedIDs, ...keepIDs]);
      for (const row of all(db, "SELECT item_id FROM mirror_items WHERE workspace_id=?", workspaceId)) {
        if (!keep.has(row.item_id)) {
          run(db, "UPDATE mirror_items SET deleted_at=?, updated_at=? WHERE workspace_id=? AND item_id=?",
            nowISO(), syncedAt, workspaceId, row.item_id);
        }
      }
    }
    resultRevision = Math.max(incomingRevision, currentRevision);
    const expiresAt = normalizeDate(body?.expiresAt);
    run(db, `INSERT INTO mirror_meta(workspace_id,last_synced_at,expires_at,sharing_enabled,policy_revision,disabled_at)
      VALUES(?,?,?,?,?,?)
      ON CONFLICT(workspace_id) DO UPDATE SET last_synced_at=excluded.last_synced_at,
        expires_at=excluded.expires_at, sharing_enabled=1,
        policy_revision=excluded.policy_revision, disabled_at=NULL`,
      workspaceId, syncedAt, expiresAt, 1, resultRevision);
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  return {
    workspaceID: workspaceId,
    syncedAt,
    expiresAt: normalizeDate(body?.expiresAt),
    accepted: deduplicated.size,
    deleted: deletedIDs.length,
    sharingEnabled: true,
    policyRevision: resultRevision
  };
}

export function disableSharing(db, workspaceId, revision = 0) {
  const incomingRevision = Math.max(0, Math.trunc(Number(revision) || 0));
  const syncedAt = nowISO();
  db.exec("BEGIN IMMEDIATE");
  let resultRevision = incomingRevision;
  try {
    const meta = get(db, "SELECT * FROM mirror_meta WHERE workspace_id=?", workspaceId);
    const currentRevision = Number(meta?.policy_revision || 0);
    if (meta && incomingRevision < currentRevision) throw new Error("stale-share-policy");
    resultRevision = Math.max(incomingRevision, currentRevision);
    for (const table of ["mirror_sync_items", "mirror_sync_deletions", "mirror_sync_batches"]) {
      run(db, `DELETE FROM ${table} WHERE sync_id IN (SELECT sync_id FROM mirror_sync_sessions WHERE workspace_id=?)`,
        workspaceId);
    }
    run(db, "DELETE FROM mirror_sync_sessions WHERE workspace_id=?", workspaceId);
    run(db, "DELETE FROM mirror_sync_results WHERE workspace_id=?", workspaceId);
    run(db, "UPDATE mirror_items SET deleted_at=?, updated_at=? WHERE workspace_id=? AND deleted_at IS NULL",
      syncedAt, syncedAt, workspaceId);
    run(db, `INSERT INTO mirror_meta(workspace_id,last_synced_at,expires_at,sharing_enabled,policy_revision,disabled_at,mirror_generation)
      VALUES(?,?,?,0,?,?,0)
      ON CONFLICT(workspace_id) DO UPDATE SET last_synced_at=excluded.last_synced_at,
        expires_at=excluded.expires_at, sharing_enabled=0,
        policy_revision=excluded.policy_revision, disabled_at=excluded.disabled_at,
        mirror_generation=0`,
      workspaceId, syncedAt, syncedAt, resultRevision, syncedAt);
    db.exec("COMMIT");
  } catch (error) {
    db.exec("ROLLBACK");
    throw error;
  }
  return { ...workspaceStatus(db, workspaceId), syncedAt };
}

export function workspaceIsActive(db, workspaceId) {
  const meta = get(db, "SELECT sharing_enabled,expires_at FROM mirror_meta WHERE workspace_id=?", workspaceId);
  if (!meta || Number(meta.sharing_enabled) === 0) return false;
  if (meta.expires_at && Date.parse(meta.expires_at) <= Date.now()) return false;
  return true;
}

export function normalizeItem(value, fallbackUpdatedAt = nowISO()) {
  const itemID = String(value?.itemID || "").trim();
  const kind = String(value?.kind || "").trim();
  if (!itemID || itemID.length > 120) throw new Error("invalid-item-id");
  if (!MIRROR_KINDS.has(kind)) throw new Error("invalid-kind");
  const payload = value?.payload && typeof value.payload === "object" ? value.payload : {};
  return {
    itemID,
    kind,
    projectID: optionalID(value?.projectID),
    recordID: optionalID(value?.recordID),
    title: String(value?.title || "").slice(0, 500),
    body: String(value?.body || "").slice(0, 200_000),
    revision: Number.isFinite(value?.revision) ? Math.max(0, Math.trunc(value.revision)) : 0,
    updatedAt: normalizeDate(value?.updatedAt) || fallbackUpdatedAt,
    deleted: value?.deleted === true,
    payload
  };
}

function optionalID(value) {
  if (value == null) return null;
  const text = String(value).trim();
  return text && text.length <= 120 ? text : null;
}

export function normalizeDate(value) {
  if (!value) return null;
  const date = new Date(value);
  return Number.isFinite(date.getTime()) ? date.toISOString() : null;
}

export function workspaceStatus(db, workspaceId) {
  const meta = get(db, "SELECT * FROM mirror_meta WHERE workspace_id=?", workspaceId);
  const count = get(db, "SELECT COUNT(*) AS count FROM mirror_items WHERE workspace_id=? AND deleted_at IS NULL", workspaceId);
  return {
    workspaceID: workspaceId,
    lastSyncedAt: meta?.last_synced_at || null,
    expiresAt: meta?.expires_at || null,
    items: Number(count?.count || 0),
    expired: meta?.expires_at ? Date.parse(meta.expires_at) <= Date.now() : false,
    sharingEnabled: meta ? Number(meta.sharing_enabled) !== 0 : false,
    policyRevision: Number(meta?.policy_revision || 0),
    generation: Number(meta?.mirror_generation || 0),
    disabledAt: meta?.disabled_at || null,
    active: workspaceIsActive(db, workspaceId)
  };
}

export function searchItems(db, workspaceId, { kind, query = "", projectID, limit = 20, offset = 0 } = {}) {
  if (!workspaceIsActive(db, workspaceId)) return [];
  const safeLimit = Math.max(1, Math.min(50, Number(limit) || 20));
  const safeOffset = Math.max(0, Math.min(5000, Number(offset) || 0));
  const conditions = ["workspace_id=?", "deleted_at IS NULL"];
  const params = [workspaceId];
  if (kind) { conditions.push("kind=?"); params.push(kind); }
  if (projectID) { conditions.push("project_id=?"); params.push(projectID); }
  const text = String(query || "").trim();
  if (text) {
    conditions.push("(title LIKE ? ESCAPE '\\' OR body LIKE ? ESCAPE '\\')");
    const escaped = `%${text.replace(/[\\%_]/g, "\\$&")}%`;
    params.push(escaped, escaped);
  }
  params.push(safeLimit, safeOffset);
  return all(db, `SELECT * FROM mirror_items WHERE ${conditions.join(" AND ")}
    ORDER BY updated_at DESC LIMIT ? OFFSET ?`, ...params).map(row => toItem(row));
}

export function getItem(db, workspaceId, itemID) {
  if (!workspaceIsActive(db, workspaceId)) return null;
  const row = get(db, "SELECT * FROM mirror_items WHERE workspace_id=? AND item_id=? AND deleted_at IS NULL", workspaceId, itemID);
  return row ? toItem(row) : null;
}

export function projectContext(db, workspaceId, projectID) {
  if (!workspaceIsActive(db, workspaceId)) return null;
  const items = all(db, "SELECT * FROM mirror_items WHERE workspace_id=? AND project_id=? AND deleted_at IS NULL ORDER BY kind, updated_at DESC", workspaceId, projectID).map(toItem);
  if (!items.length) return null;
  const project = items.find(item => item.kind === "project");
  const sections = {};
  for (const item of items) {
    if (item.kind === "project") continue;
    (sections[item.kind] ||= []).push(item);
  }
  return {
    projectID,
    title: project?.title || sections.project?.[0]?.title || "Project",
    overview: project?.body || "",
    sections,
    lastSyncedAt: workspaceStatus(db, workspaceId).lastSyncedAt
  };
}

function toItem(row) {
  let payload = {};
  try { payload = JSON.parse(row.payload_json); } catch {}
  return {
    itemID: row.item_id,
    kind: row.kind,
    projectID: row.project_id,
    recordID: row.record_id,
    title: row.title,
    body: row.body,
    revision: row.revision,
    updatedAt: row.updated_at,
    payload
  };
}
