import { get, run } from "./db.js";
import { audit } from "./db.js";
import { nowISO } from "./config.js";
import { uuid, sha256, randomToken } from "./crypto.js";

export class JobQueue {
  constructor(db, { registry, concurrency = 1, timeoutMs = 15 * 60_000 }) {
    this.db = db;
    this.registry = registry;
    this.concurrency = concurrency;
    this.timeoutMs = timeoutMs;
    this.running = new Map();
    this.pumping = false;
    this.timer = null;
    // A process restart cannot know whether an external agent is still running.
    // Fail the job visibly instead of leaving it Running forever.
    run(db, "UPDATE jobs SET status='failed',error='bridge-restarted',updated_at=? WHERE status='running'", nowISO());
    // Prompts and results are retained only as long as an app can resume.
    const cutoff = new Date(Date.now() - 7 * 24 * 60 * 60_000).toISOString();
    run(db, "DELETE FROM jobs WHERE status IN ('completed','failed','cancelled') AND created_at<?", cutoff);
  }

  start() {
    this.timer = setInterval(() => this.pump(), 500);
    this.timer.unref?.();
    this.pump();
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
    for (const controller of this.running.values()) controller.abort();
    this.running.clear();
  }

  enqueue({ deviceId, request, idempotencyKey = null }) {
    const key = idempotencyKey ? sha256(`${deviceId}:${idempotencyKey}`) : null;
    if (key) {
      const existing = get(this.db, "SELECT * FROM jobs WHERE device_id=? AND idempotency_key=?", deviceId, key);
      if (existing) return this.view(existing);
    }
    const id = uuid();
    const now = nowISO();
    run(this.db,
      "INSERT INTO jobs(id,device_id,idempotency_key,status,request_json,created_at,updated_at) VALUES(?,?,?,?,?,?,?)",
      id, deviceId, key, "queued", JSON.stringify(request), now, now);
    audit(this.db, "job.queued", deviceId, id);
    this.pump();
    return this.getForDevice(id, deviceId);
  }

  getForDevice(id, deviceId) {
    return this.view(get(this.db, "SELECT * FROM jobs WHERE id=? AND device_id=?", id, deviceId));
  }

  cancelForDevice(id, deviceId) {
    const row = get(this.db, "SELECT * FROM jobs WHERE id=? AND device_id=?", id, deviceId);
    if (!row) return null;
    if (row.status === "queued") {
      run(this.db, "UPDATE jobs SET status='cancelled',updated_at=? WHERE id=?", nowISO(), id);
    } else if (row.status === "running") {
      this.running.get(id)?.abort();
    }
    audit(this.db, "job.cancelled", deviceId, id);
    return this.getForDevice(id, deviceId);
  }

  deleteForDevice(id, deviceId) {
    const row = get(this.db, "SELECT * FROM jobs WHERE id=? AND device_id=?", id, deviceId);
    if (!row) return false;
    if (row.status === "running") this.running.get(id)?.abort();
    run(this.db, "DELETE FROM jobs WHERE id=?", id);
    return true;
  }

  view(row) {
    if (!row) return null;
    let request = null, result = null;
    try { request = JSON.parse(row.request_json); } catch {}
    try { result = row.result_json ? JSON.parse(row.result_json) : null; } catch {}
    return {
      id: row.id,
      status: row.status,
      request,
      result,
      error: row.error,
      createdAt: row.created_at,
      updatedAt: row.updated_at
    };
  }

  async pump() {
    if (this.pumping || this.running.size >= this.concurrency) return;
    this.pumping = true;
    try {
      while (this.running.size < this.concurrency) {
        const row = get(this.db, "SELECT * FROM jobs WHERE status='queued' ORDER BY created_at LIMIT 1");
        if (!row) break;
        this.execute(row);
      }
    } finally {
      this.pumping = false;
    }
  }

  execute(row) {
    const controller = new AbortController();
    const id = row.id;
    this.running.set(id, controller);
    run(this.db, "UPDATE jobs SET status='running',updated_at=? WHERE id=?", nowISO(), id);
    let request;
    try { request = JSON.parse(row.request_json); } catch { request = null; }
    const timeout = setTimeout(() => controller.abort(), this.timeoutMs);
    Promise.resolve().then(async () => {
      if (!request) throw new Error("invalid-request");
      const agent = this.registry.get(request.engineID);
      if (!agent) throw new Error("agent-unavailable");
      const capability = await agent.healthCheck();
      if (!capability.available) throw new Error(`agent-unavailable:${capability.reason || "unknown"}`);
      const response = await agent.execute({
        prompt: request.prompt,
        model: request.modelID || null,
        schema: request.outputSchema || null,
        timeoutMs: this.timeoutMs,
        signal: controller.signal
      });
      return response;
    }).then(response => {
      if (controller.signal.aborted) throw new Error("cancelled");
      run(this.db, "UPDATE jobs SET status='completed',result_json=?,updated_at=? WHERE id=?",
        JSON.stringify({ text: response.text, usage: response.usage ?? null }), nowISO(), id);
      audit(this.db, "job.completed", row.device_id, id);
    }).catch(error => {
      const cancelled = error?.message === "cancelled" || controller.signal.aborted;
      run(this.db, "UPDATE jobs SET status=?,error=?,updated_at=? WHERE id=?",
        cancelled ? "cancelled" : "failed", String(error?.message || "failed").slice(0, 300), nowISO(), id);
      audit(this.db, cancelled ? "job.cancelled" : "job.failed", row.device_id, id);
    }).finally(() => {
      clearTimeout(timeout);
      this.running.delete(id);
      this.pump();
    });
  }
}
