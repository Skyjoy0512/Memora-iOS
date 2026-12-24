import { get, run } from "./db.js";
import { audit } from "./db.js";
import { nowISO } from "./config.js";
import { uuid, sha256, randomToken } from "./crypto.js";

export class JobQueue {
  constructor(db, { registry, concurrency = 1, timeoutMs = 15 * 60_000, eventRetentionMs = 60_000 }) {
    this.db = db;
    this.registry = registry;
    this.concurrency = concurrency;
    this.timeoutMs = timeoutMs;
    this.eventRetentionMs = eventRetentionMs;
    this.running = new Map();
    this.events = new Map();
    this.sequences = new Map();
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
    this.publish(id, { type: "status", status: "queued" });
    this.pump();
    return this.getForDevice(id, deviceId);
  }

  publish(id, event) {
    const seq = (this.sequences.get(id) || 0) + 1;
    this.sequences.set(id, seq);
    let list = this.events.get(id) || [];
    // Partial text is a replaceable snapshot: keep only the newest text event
    // so a long stream cannot grow memory without bound. Monotonic seq values
    // let SSE readers continue after an older snapshot is replaced.
    if (event.type === "text") list = list.filter(item => item.type !== "text");
    list.push({ seq, at: nowISO(), ...event });
    if (list.length > 4096) list.splice(0, list.length - 4096);
    this.events.set(id, list);
    if (event.type === "done") {
      // Keep the terminal events long enough for a reconnecting client, then
      // release the buffer; the persisted job remains available for polling.
      const timer = setTimeout(() => {
        if (this.events.get(id) === list) {
          this.events.delete(id);
          this.sequences.delete(id);
        }
      }, this.eventRetentionMs);
      timer.unref?.();
    }
  }

  eventsForDevice(id, deviceId) {
    const row = get(this.db, "SELECT status,result_json,error FROM jobs WHERE id=? AND device_id=?", id, deviceId);
    if (!row) return null;
    const terminal = ["completed", "failed", "cancelled"].includes(row.status);
    let events = this.events.get(id) || [];
    if (!events.length && terminal) {
      // The in-memory buffer is pruned shortly after completion. A reconnect
      // still gets one terminal snapshot from the persisted job, so it does
      // not need to fall back to polling just because it arrived late.
      events = [];
      // Synthetic events use high, stable sequence numbers so a reader that
      // was already connected before pruning still receives the terminal
      // snapshot exactly once.
      let seq = Number.MAX_SAFE_INTEGER - 8;
      const push = event => events.push({ seq: ++seq, ...event });
      if (row.status === "completed") {
        let result = null;
        try { result = row.result_json ? JSON.parse(row.result_json) : null; } catch {}
        if (typeof result?.text === "string") push({ type: "result", text: result.text });
        push({ type: "done", status: "completed" });
      } else if (row.status === "failed") {
        push({ type: "error", error: row.error || "failed" });
        push({ type: "done", status: "failed" });
      } else {
        push({ type: "done", status: "cancelled" });
      }
    }
    return { events, status: row.status, terminal };
  }

  getForDevice(id, deviceId) {
    return this.view(get(this.db, "SELECT * FROM jobs WHERE id=? AND device_id=?", id, deviceId));
  }

  cancelForDevice(id, deviceId) {
    const row = get(this.db, "SELECT * FROM jobs WHERE id=? AND device_id=?", id, deviceId);
    if (!row) return null;
    if (row.status === "queued") {
      run(this.db, "UPDATE jobs SET status='cancelled',updated_at=? WHERE id=?", nowISO(), id);
      this.publish(id, { type: "done", status: "cancelled" });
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
    this.events.delete(id);
    this.sequences.delete(id);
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
    this.publish(id, { type: "status", status: "running" });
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
        signal: controller.signal,
        onPartial: text => this.publish(id, { type: "text", text })
      });
      return response;
    }).then(response => {
      if (controller.signal.aborted) throw new Error("cancelled");
      const result = { text: response.text, usage: response.usage ?? null };
      run(this.db, "UPDATE jobs SET status='completed',result_json=?,updated_at=? WHERE id=?",
        JSON.stringify(result), nowISO(), id);
      this.publish(id, { type: "result", text: response.text });
      this.publish(id, { type: "done", status: "completed" });
      audit(this.db, "job.completed", row.device_id, id);
    }).catch(error => {
      const cancelled = error?.message === "cancelled" || controller.signal.aborted;
      const status = cancelled ? "cancelled" : "failed";
      run(this.db, "UPDATE jobs SET status=?,error=?,updated_at=? WHERE id=?",
        status, String(error?.message || "failed").slice(0, 300), nowISO(), id);
      this.publish(id, { type: "error", error: String(error?.message || "failed").slice(0, 300) });
      this.publish(id, { type: "done", status });
      audit(this.db, cancelled ? "job.cancelled" : "job.failed", row.device_id, id);
    }).finally(() => {
      clearTimeout(timeout);
      this.running.delete(id);
      this.pump();
    });
  }
}
