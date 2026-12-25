import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { once } from "node:events";
import { run as dbRun } from "../src/db.js";
import { openDatabase } from "../src/db.js";
import { createBridgeServer } from "../src/server.js";
import { JobQueue } from "../src/jobs.js";
import { createMCPToken, mcpTokenIsValid, revokeDevice, startPairing } from "../src/pairing.js";
import { applySnapshot, disableSharing, getItem, searchItems, workspaceStatus } from "../src/mirror.js";
import { cancelSyncSessions, finalizeSyncSession, stageSyncBatch, startSyncSession, syncSessionStatus } from "../src/sync.js";
import { createMCPServer } from "../src/mcp/server.js";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";
import { sha256 } from "../src/crypto.js";
import { runProcess } from "../src/security/process.js";

function tempDirectory() {
  return fs.mkdtempSync(path.join(os.tmpdir(), "memora-bridge-test-"));
}

function fakeRegistry() {
  const agent = {
    id: "codex",
    name: "Codex",
    async healthCheck() { return { available: true, reason: null, models: ["codex"] }; },
    async execute({ prompt }) { return { text: `answer:${prompt.length}`, usage: null }; }
  };
  return {
    get: id => id === "codex" ? agent : null,
    all: () => [agent],
    resolve: model => model.startsWith("codex") ? { agent, engineID: "codex", model: model.includes(":") ? model.split(":").slice(1).join(":") : null } : null,
    capabilities: async () => [{ id: "codex", name: "Codex", available: true, reason: null, models: ["codex"] }]
  };
}

async function startTestBridge(options = {}) {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  const registry = options.registry || fakeRegistry();
  const config = {
    noTls: true, port: 0, host: "127.0.0.1", publicHost: null,
    dbPath: path.join(dir, "bridge.sqlite"), maxBodyBytes: 2 * 1024 * 1024,
    concurrency: 1, jobTimeoutMs: 30_000
  };
  const queue = new JobQueue(db, {
    registry, concurrency: 1, timeoutMs: 30_000,
    eventRetentionMs: options.eventRetentionMs ?? 60_000
  });
  const server = createBridgeServer({ config, db, registry, queue, certificateFingerprint: null });
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const base = `http://127.0.0.1:${server.address().port}`;
  return { dir, db, server, queue, base };
}


function openCodeLimitsFixture() {
  const fixture = JSON.parse(fs.readFileSync(
    new URL("./fixtures/opencode-models-v2.6.5.json", import.meta.url), "utf8"));
  const root = tempDirectory();
  const bin = path.join(root, "bin");
  const cacheDir = path.join(root, "cache");
  fs.mkdirSync(bin);
  const statePath = path.join(root, "state.json");
  const serveLog = path.join(root, "serve.log");
  const state = {
    version: "opencode v2.6.5",
    fixture,
    fail: false,
    delayMs: 0
  };
  const writeState = patch => {
    Object.assign(state, patch);
    fs.writeFileSync(statePath, JSON.stringify(state));
    return state;
  };
  writeState({});
  const script = `#!/usr/bin/env node
const fs = require("node:fs");
const http = require("node:http");
const statePath = ${JSON.stringify(statePath)};
const serveLog = ${JSON.stringify(serveLog)};
const args = process.argv.slice(2);
const command = args[0];
let state;
try { state = JSON.parse(fs.readFileSync(statePath, "utf8")); } catch { process.exit(1); }
if (command === "--version") {
  process.stdout.write(String(state.version || "") + "\\n");
  process.exit(0);
}
if (command === "models") {
  if (args[1] === "--verbose") process.exit(1);
  const ids = (state.fixture?.data || []).filter(entry => entry && entry.enabled !== false)
    .map(entry => entry.providerID + "/" + entry.id);
  process.stdout.write(ids.join("\\n") + "\\n");
  process.exit(0);
}
if (command === "service" && args[1] === "status") {
  process.stdout.write("stopped\\n");
  process.exit(0);
}
if (command === "serve") {
  fs.appendFileSync(serveLog, "serve\\n");
  if (state.fail) process.exit(1);
  const port = Number(args[args.indexOf("--port") + 1]);
  const start = () => {
    const server = http.createServer((req, res) => {
      if (req.url === "/api/model") {
        res.writeHead(200, { "content-type": "application/json" });
        res.end(JSON.stringify(state.fixture));
      } else {
        res.writeHead(404);
        res.end();
      }
    });
    server.listen(port, "127.0.0.1");
    process.on("SIGTERM", () => server.close(() => process.exit(0)));
  };
  if (state.delayMs > 0) setTimeout(start, state.delayMs);
  else start();
  return;
}
if (command === "api") {
  if (state.fail) process.exit(1);
  process.stdout.write(JSON.stringify(state.fixture));
  process.exit(0);
}
process.exit(1);
`;
  fs.writeFileSync(path.join(bin, "opencode"), script, { mode: 0o755 });
  const serveStarts = () => fs.existsSync(serveLog)
    ? fs.readFileSync(serveLog, "utf8").split("\n").filter(Boolean).length
    : 0;
  return {
    fixture, root, bin, cacheDir, writeState, serveStarts,
    cleanup: () => fs.rmSync(root, { recursive: true, force: true })
  };
}

async function pair(base, db, options = {}) {
  const started = startPairing(db, { deviceName: "Test iPhone", workspaceId: "personal", ...options });
  let response = await fetch(`${base}/v1/pairing/complete`, {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ code: started.code, deviceName: "Test iPhone" })
  });
  assert.equal(response.status, 200);
  return response.json();
}

test("pair once, reject reuse, authenticate requests", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const started = startPairing(db, { deviceName: "iPhone" });
    const complete = await (await fetch(`${base}/v1/pairing/complete`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ code: started.code })
    })).json();
    assert.ok(complete.token.length > 30);
    const reused = await fetch(`${base}/v1/pairing/complete`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ code: started.code })
    });
    assert.equal(reused.status, 400);
    const unauthorized = await fetch(`${base}/v1/capabilities`);
    assert.equal(unauthorized.status, 401);
    const capabilities = await fetch(`${base}/v1/capabilities`, {
      headers: { authorization: `Bearer ${complete.token}` }
    });
    assert.equal(capabilities.status, 200);
    assert.equal((await capabilities.json()).agents[0].id, "codex");
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("OpenAI-compatible completion and SSE use only the paired agent", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const { token } = await pair(base, db);
    const body = { model: "codex", messages: [{ role: "system", content: "sys" }, { role: "user", content: "hello" }] };
    const response = await fetch(`${base}/v1/chat/completions`, {
      method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
      body: JSON.stringify(body)
    });
    assert.equal(response.status, 200);
    const json = await response.json();
    assert.match(json.choices[0].message.content, /^answer:/);
    assert.equal(json.usage, null);
    const stream = await fetch(`${base}/v1/chat/completions`, {
      method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
      body: JSON.stringify({ ...body, stream: true })
    });
    assert.equal(stream.status, 200);
    const text = await stream.text();
    assert.match(text, /data: \{/);
    assert.match(text, /\[DONE\]/);
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("job idempotency, cancellation and device isolation", async () => {
  const { server, base, db, queue, dir } = await startTestBridge();
  queue.start();
  try {
    const first = await pair(base, db);
    const second = await pair(base, db);
    const body = { engineID: "codex", prompt: "test prompt", idempotencyKey: "same" };
    const created = await fetch(`${base}/v1/jobs`, {
      method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${first.token}` },
      body: JSON.stringify(body)
    });
    assert.equal(created.status, 202);
    const job = (await created.json()).job;
    const duplicate = await fetch(`${base}/v1/jobs`, {
      method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${first.token}` },
      body: JSON.stringify(body)
    });
    assert.equal((await duplicate.json()).job.id, job.id);
    const other = await fetch(`${base}/v1/jobs/${job.id}`, {
      headers: { authorization: `Bearer ${second.token}` }
    });
    assert.equal(other.status, 404);
    for (let i = 0; i < 50; i++) {
      const state = await (await fetch(`${base}/v1/jobs/${job.id}`, {
        headers: { authorization: `Bearer ${first.token}` }
      })).json();
      if (state.job.status === "completed") break;
      await new Promise(resolve => setTimeout(resolve, 20));
    }
    const final = await (await fetch(`${base}/v1/jobs/${job.id}`, {
      headers: { authorization: `Bearer ${first.token}` }
    })).json();
    assert.equal(final.job.status, "completed");
    assert.match(final.job.result.text, /^answer:/);
  } finally {
    queue.stop();
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("job events keep one partial snapshot, stream terminal results and prune memory", async () => {
  const partialAgent = {
    id: "claude-code",
    name: "Claude Code",
    async healthCheck() { return { available: true, reason: null, models: ["sonnet"] }; },
    async execute({ onPartial }) {
      for (const snapshot of ["途中", "途中の", "途中の回答"]) {
        onPartial?.(snapshot);
        await new Promise(resolve => setTimeout(resolve, 15));
      }
      return { text: "途中の回答", usage: null };
    }
  };
  const registry = {
    get: id => id === "claude-code" ? partialAgent : null,
    all: () => [partialAgent],
    resolve: model => model.startsWith("claude-code")
      ? { agent: partialAgent, engineID: "claude-code", model: null } : null,
    capabilities: async () => [{ id: "claude-code", name: "Claude Code", available: true, reason: null, models: ["sonnet"] }]
  };
  const { server, base, db, queue, dir } = await startTestBridge({ registry, eventRetentionMs: 500 });
  queue.start();
  try {
    const { token } = await pair(base, db);
    const created = await fetch(`${base}/v1/jobs`, {
      method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
      body: JSON.stringify({ engineID: "claude-code", prompt: "stream please", idempotencyKey: "stream-1" })
    });
    assert.equal(created.status, 202);
    const job = (await created.json()).job;
    const eventsResponse = await fetch(`${base}/v1/jobs/${job.id}/events`, {
      headers: { authorization: `Bearer ${token}` }
    });
    assert.equal(eventsResponse.status, 200);
    assert.match(eventsResponse.headers.get("content-type"), /text\/event-stream/);
    const body = await eventsResponse.text();
    assert.match(body, /"type":"result","text":"途中の回答"/);
    assert.match(body, /"type":"done","status":"completed"/);
    assert.match(body, /\[DONE\]/);
    const buffered = queue.events.get(job.id) || [];
    assert.equal(buffered.filter(event => event.type === "text").length, 1,
      "only the latest partial snapshot is retained");
    assert.equal(buffered.find(event => event.type === "text").text, "途中の回答");
    await new Promise(resolve => setTimeout(resolve, 650));
    assert.equal(queue.events.has(job.id), false, "terminal events are pruned shortly after completion");
    // After pruning, a late reconnect still receives a terminal snapshot from the persisted job.
    const deviceRow = db.prepare("SELECT device_id FROM jobs WHERE id=?").get(job.id);
    const snapshot = queue.eventsForDevice(job.id, deviceRow.device_id);
    assert.deepEqual(snapshot.events.map(event => event.type), ["result", "done"]);
    assert.equal(snapshot.events[0].text, "途中の回答");
    assert.equal(snapshot.terminal, true);
  } finally {
    queue.stop();
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("jobs recover across restarts, cancel queued/running work and delete idempotently", async () => {
  const dir = tempDirectory();
  const pathValue = path.join(dir, "bridge.sqlite");
  const db = openDatabase(pathValue);
  const slowAgent = {
    id: "codex",
    name: "Codex",
    async healthCheck() { return { available: true, reason: null, models: ["codex"] }; },
    execute({ signal }) {
      return new Promise((resolve, reject) => {
        const abort = () => reject(new Error("cancelled"));
        if (signal?.aborted) return abort();
        signal?.addEventListener("abort", abort, { once: true });
        setTimeout(() => resolve({ text: "slow done", usage: null }), 10_000);
      });
    }
  };
  const slowRegistry = {
    get: id => id === "codex" ? slowAgent : null,
    all: () => [slowAgent],
    resolve: model => model.startsWith("codex") ? { agent: slowAgent, engineID: "codex", model: null } : null,
    capabilities: async () => [{ id: "codex", name: "Codex", available: true, reason: null, models: ["codex"] }]
  };
  const queue = new JobQueue(db, { registry: slowRegistry, concurrency: 1, timeoutMs: 60_000 });
  queue.start();
  try {
    const first = queue.enqueue({ deviceId: "dev-1", request: { engineID: "codex", prompt: "slow" }, idempotencyKey: "slow-1" });
    const second = queue.enqueue({ deviceId: "dev-1", request: { engineID: "codex", prompt: "queued" }, idempotencyKey: "slow-2" });
    for (let i = 0; i < 100 && queue.getForDevice(first.id, "dev-1").status !== "running"; i++) {
      await new Promise(resolve => setTimeout(resolve, 5));
    }
    assert.equal(queue.getForDevice(first.id, "dev-1").status, "running");
    assert.equal(queue.cancelForDevice(second.id, "dev-1").status, "cancelled");
    const cancelled = queue.cancelForDevice(first.id, "dev-1");
    assert.equal(cancelled.status, "running", "abort is asynchronous");
    for (let i = 0; i < 100 && queue.getForDevice(first.id, "dev-1").status === "running"; i++) {
      await new Promise(resolve => setTimeout(resolve, 5));
    }
    assert.equal(queue.getForDevice(first.id, "dev-1").status, "cancelled");
    assert.equal(queue.deleteForDevice(second.id, "dev-1"), true);
    assert.equal(queue.getForDevice(second.id, "dev-1"), null);

    // A completed job keeps its idempotency result across a queue restart.
    queue.stop();
    dbRun(db,
      "INSERT INTO jobs(id,device_id,idempotency_key,status,request_json,result_json,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?)",
      "11111111-1111-4111-8111-111111111111", "dev-1", sha256("dev-1:done-key"), "completed",
      JSON.stringify({ engineID: "codex", prompt: "done" }), JSON.stringify({ text: "saved result", usage: null }),
      nowISOForTest(), nowISOForTest());
    const duplicate = queue.enqueue({
      deviceId: "dev-1", request: { engineID: "codex", prompt: "done" }, idempotencyKey: "done-key"
    });
    assert.equal(duplicate.id, "11111111-1111-4111-8111-111111111111");
    assert.equal(duplicate.status, "completed");
    assert.equal(duplicate.result.text, "saved result");

    // A running row left by a crashed process is failed visibly on reopen.
    dbRun(db,
      "INSERT INTO jobs(id,device_id,idempotency_key,status,request_json,created_at,updated_at) VALUES(?,?,?,?,?,?,?)",
      "22222222-2222-4222-8222-222222222222", "dev-1", null, "running",
      JSON.stringify({ engineID: "codex", prompt: "crash" }), nowISOForTest(), nowISOForTest());
    const restarted = new JobQueue(db, { registry: slowRegistry, concurrency: 1, timeoutMs: 60_000 });
    const failed = restarted.getForDevice("22222222-2222-4222-8222-222222222222", "dev-1");
    assert.equal(failed.status, "failed");
    assert.equal(failed.error, "bridge-restarted");
    assert.equal(restarted.getForDevice("11111111-1111-4111-8111-111111111111", "other-device"), null);
  } finally {
    queue.stop();
    try { db.close(); } catch {}
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

function nowISOForTest() { return new Date().toISOString(); }

test("agent adapters keep third-party tools and subscription auth out", () => {
  const opencode = fs.readFileSync(new URL("../src/agents/opencode.js", import.meta.url), "utf8");
  for (const permission of ["read", "edit", "glob", "grep", "list", "bash", "task",
    "external_directory", "todowrite", "question", "webfetch", "websearch", "lsp",
    "doom_loop", "skill"]) {
    assert.match(opencode, new RegExp(`${permission}: "deny"`), permission);
  }
  assert.match(opencode, /"\*": "deny"/);
  const claude = fs.readFileSync(new URL("../src/agents/claude.js", import.meta.url), "utf8");
  assert.match(claude, /--bare/);
  assert.match(claude, /--tools/);
  assert.match(claude, /ANTHROPIC_API_KEY/);
  assert.doesNotMatch(claude, /dangerously/);
  const codex = fs.readFileSync(new URL("../src/agents/codex.js", import.meta.url), "utf8");
  assert.match(codex, /--sandbox/);
  assert.match(codex, /read-only/);
  assert.match(codex, /--ignore-user-config/);
  assert.match(codex, /CODEX_HOME/);
});

test("agent timeout kills a child that ignores SIGTERM", async () => {
  let pid = null;
  await assert.rejects(runProcess({
    command: process.execPath,
    args: ["-e", 'process.on("SIGTERM",()=>{}); setInterval(()=>{},1000)'],
    timeoutMs: 100,
    onSpawn: value => { pid = value; }
  }), /timeout/);
  await new Promise(resolve => setTimeout(resolve, 2_500));
  assert.ok(pid);
  assert.throws(() => process.kill(pid, 0), /ESRCH/);
});

test("process output decodes split UTF-8 safely", async () => {
  const result = await runProcess({
    command: process.execPath,
    args: ["-e", 'process.stdout.write(Buffer.from([0xE3])); setTimeout(()=>process.stdout.write(Buffer.from([0x81,0x82])),10)'],
    timeoutMs: 5_000
  });
  assert.equal(result.stdout, "あ");
});

test("pairing start is not available over HTTP and attempts are bounded", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const startResponse = await fetch(`${base}/v1/pairing/start`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ deviceName: "Attacker", workspaceId: "personal" })
    });
    assert.equal(startResponse.status, 401);

    const code = startPairing(db, { deviceName: "iPhone" }).code;
    let limited = null;
    for (let i = 0; i < 10; i++) {
      const response = await fetch(`${base}/v1/pairing/complete`, {
        method: "POST", headers: { "content-type": "application/json" },
        body: JSON.stringify({ code: String(10000000 + i) })
      });
      if (response.status === 429) { limited = response; break; }
      assert.equal(response.status, 400);
    }
    assert.ok(limited, "pairing attempts must eventually be rate limited");
    const blockedValid = await fetch(`${base}/v1/pairing/complete`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ code })
    });
    assert.equal(blockedValid.status, 429);
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("expired codes, revoked devices and invalid workspaces are refused", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const expired = startPairing(db, { deviceName: "iPhone" });
    db.prepare("UPDATE pairing_codes SET expires_at=? WHERE code_hash=?").run(
      new Date(Date.now() - 1_000).toISOString(),
      sha256(expired.code)
    );
    const expiredResponse = await fetch(`${base}/v1/pairing/complete`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ code: expired.code })
    });
    assert.equal(expiredResponse.status, 400);

    assert.throws(() => startPairing(db, { workspaceId: "../../etc" }), /invalid-workspace/);

    const paired = await pair(base, db);
    revokeDevice(db, paired.deviceID);
    const revoked = await fetch(`${base}/v1/capabilities`, {
      headers: { authorization: `Bearer ${paired.token}` }
    });
    assert.equal(revoked.status, 401);
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sharing disable revokes access, rejects stale snapshots and enforces expiry", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    applySnapshot(db, "personal", {
      syncedAt: "2026-12-14T00:00:00.000Z",
      expiresAt: "2099-01-01T00:00:00.000Z",
      sharePolicy: { enabled: true, revision: 2 },
      items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "secret", revision: 1 }]
    });
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 1);
    assert.equal(workspaceStatus(db, "personal").active, true);

    disableSharing(db, "personal", 3);
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 0);
    assert.equal(getItem(db, "personal", "record-1"), null);
    assert.equal(workspaceStatus(db, "personal").active, false);
    assert.equal(workspaceStatus(db, "personal").sharingEnabled, false);

    assert.throws(() => applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 2 },
      items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "stale", revision: 2 }]
    }), /stale-share-policy/);

    assert.throws(() => applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 3 },
      items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "same", revision: 3 }]
    }), /stale-share-policy/);

    applySnapshot(db, "personal", {
      expiresAt: "2099-01-01T00:00:00.000Z",
      sharePolicy: { enabled: true, revision: 4 },
      items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "new", revision: 3 }]
    });
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 1);

    applySnapshot(db, "personal", {
      expiresAt: "2000-01-01T00:00:00.000Z",
      sharePolicy: { enabled: true, revision: 5 },
      items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "expired", revision: 4 }]
    });
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 0);
    assert.equal(workspaceStatus(db, "personal").expired, true);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("staged sync is atomic, resumable only when complete, and cancelled by disable", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 1 },
      items: [
        { itemID: "old-a", kind: "record", recordID: "old-a", title: "Old A", body: "a", revision: 1 },
        { itemID: "old-b", kind: "record", recordID: "old-b", title: "Old B", body: "b", revision: 1 }
      ],
      full: true
    });
    startSyncSession(db, "personal", {
      syncID: "sync-1", totalBatches: 2,
      sharePolicy: { enabled: true, revision: 2 },
      syncedAt: "2026-12-14T00:00:00.000Z"
    });
    stageSyncBatch(db, "personal", {
      syncID: "sync-1", sequence: 0,
      items: [{ itemID: "new-a", kind: "record", recordID: "new-a", title: "New A", body: "a", revision: 1 }]
    });
    assert.equal(searchItems(db, "personal", {}).length, 2);
    assert.equal(searchItems(db, "personal", { query: "New A" }).length, 0);
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "sync-1" }), /sync-incomplete/);
    stageSyncBatch(db, "personal", {
      syncID: "sync-1", sequence: 1,
      items: [{ itemID: "new-b", kind: "record", recordID: "new-b", title: "New B", body: "b", revision: 1 }]
    });
    const committed = finalizeSyncSession(db, "personal", { syncID: "sync-1" });
    assert.equal(committed.accepted, 2);
    assert.equal(searchItems(db, "personal", {}).length, 2);
    assert.equal(searchItems(db, "personal", { query: "Old" }).length, 0);

    startSyncSession(db, "personal", {
      syncID: "sync-2", totalBatches: 2,
      sharePolicy: { enabled: true, revision: 3 }
    });
    stageSyncBatch(db, "personal", {
      syncID: "sync-2", sequence: 0,
      items: [{ itemID: "partial", kind: "record", recordID: "partial", title: "Partial", body: "p", revision: 1 }]
    });
    assert.equal(searchItems(db, "personal", { query: "Partial" }).length, 0);
    disableSharing(db, "personal", 4);
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "sync-2" }), /sync-not-found/);
    assert.equal(searchItems(db, "personal", {}).length, 0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

function syncItem(index, prefix = "item", body = "x") {
  return {
    itemID: `${prefix}-${index}`, kind: "record", recordID: `${prefix}-${index}`,
    title: `${prefix} ${index}`, body, revision: 1
  };
}

function stageBatches(db, syncID, items, batchSize = 500) {
  const batches = [];
  for (let start = 0; start < items.length; start += batchSize) {
    batches.push(items.slice(start, start + batchSize));
  }
  if (!batches.length) batches.push([]);
  batches.forEach((items, sequence) => {
    stageSyncBatch(db, "personal", { syncID, sequence, items });
  });
  return batches.length;
}

function itemCount(db) {
  return Number(db.prepare("SELECT COUNT(*) AS count FROM mirror_items WHERE workspace_id='personal' AND deleted_at IS NULL").get().count);
}

test("sync sessions accept 0, 1, 500, 501, 1,000 and 5,000 items", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    for (const count of [0, 1, 500, 501, 1_000, 5_000]) {
      const syncID = `size-${count}`;
      const total = Math.max(1, Math.ceil(count / 500));
      startSyncSession(db, "personal", {
        syncID, totalBatches: total,
        sharePolicy: { enabled: true, revision: 1 },
        syncedAt: "2026-12-14T00:00:00.000Z",
        expiresAt: "2099-01-01T00:00:00.000Z"
      });
      stageBatches(db, syncID, Array.from({ length: count }, (_, index) => syncItem(index, `size-${count}`)));
      const result = finalizeSyncSession(db, "personal", { syncID });
      assert.equal(result.accepted, count, `accepted ${count}`);
      assert.equal(itemCount(db), count, `stored ${count}`);
    }

    startSyncSession(db, "personal", { syncID: "single-501", totalBatches: 1 });
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "single-501", sequence: 0,
      items: Array.from({ length: 501 }, (_, index) => syncItem(index, "single"))
    }), /too-many-items/);
    cancelSyncSessions(db, "personal");

    startSyncSession(db, "personal", {
      syncID: "cap-5001", totalBatches: 11,
      sharePolicy: { enabled: true, revision: 1 }
    });
    for (let sequence = 0; sequence < 10; sequence++) {
      stageSyncBatch(db, "personal", {
        syncID: "cap-5001", sequence,
        items: Array.from({ length: 500 }, (_, index) => syncItem(sequence * 500 + index, "cap"))
      });
    }
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "cap-5001", sequence: 10,
      items: [syncItem(5000, "cap")]
    }), /sync-too-large/);
    cancelSyncSessions(db, "personal");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync sessions accept more than 2 MB total while each batch stays bounded", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    const long = "あ".repeat(100_000);
    startSyncSession(db, "personal", {
      syncID: "large-bytes", totalBatches: 6,
      sharePolicy: { enabled: true, revision: 1 }
    });
    for (let sequence = 0; sequence < 6; sequence++) {
      stageSyncBatch(db, "personal", {
        syncID: "large-bytes", sequence,
        items: Array.from({ length: 5 }, (_, index) => syncItem(sequence * 5 + index, "large", long))
      });
    }
    const result = finalizeSyncSession(db, "personal", { syncID: "large-bytes" });
    assert.equal(result.accepted, 30);
    assert.equal(getItem(db, "personal", "large-0").body.length, 100_000);

    startSyncSession(db, "personal", {
      syncID: "single-too-large", totalBatches: 1,
      sharePolicy: { enabled: true, revision: 1 }
    });
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "single-too-large", sequence: 0,
      items: Array.from({ length: 11 }, (_, index) => syncItem(index, "oversize", "x".repeat(200_000)))
    }), /snapshot-too-large/);
    cancelSyncSessions(db, "personal");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync batches are idempotent, order-independent and conflict on changed payloads", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", { syncID: "ordered", totalBatches: 2 });
    stageSyncBatch(db, "personal", { syncID: "ordered", sequence: 1, items: [syncItem(1, "ordered")] });
    const duplicate = stageSyncBatch(db, "personal", { syncID: "ordered", sequence: 1, items: [syncItem(1, "ordered")] });
    assert.equal(duplicate.idempotent, true);
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "ordered", sequence: 1, items: [syncItem(1, "ordered", "changed")]
    }), /batch-conflict/);
    stageSyncBatch(db, "personal", { syncID: "ordered", sequence: 0, items: [syncItem(0, "ordered")] });
    const result = finalizeSyncSession(db, "personal", { syncID: "ordered" });
    assert.equal(result.accepted, 2);
    const retry = finalizeSyncSession(db, "personal", { syncID: "ordered" });
    assert.equal(retry.accepted, 2);
    assert.equal(retry.alreadyFinalized, true);
    assert.throws(() => startSyncSession(db, "personal", { syncID: "ordered", totalBatches: 2 }), /sync-already-finalized/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync sessions survive a restart and stay inside their workspace", () => {
  const dir = tempDirectory();
  const pathValue = path.join(dir, "bridge.sqlite");
  let db = openDatabase(pathValue);
  try {
    startSyncSession(db, "personal", { syncID: "restart", totalBatches: 1 });
    stageSyncBatch(db, "personal", { syncID: "restart", sequence: 0, items: [syncItem(0, "restart")] });
    assert.throws(() => stageSyncBatch(db, "other", { syncID: "restart", sequence: 0, items: [] }), /sync-not-found/);
    assert.throws(() => finalizeSyncSession(db, "other", { syncID: "restart" }), /sync-not-found/);
    db.close();
    db = openDatabase(pathValue);
    const result = finalizeSyncSession(db, "personal", { syncID: "restart" });
    assert.equal(result.accepted, 1);
  } finally {
    try { db.close(); } catch {}
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("an older session cannot overwrite a newer policy", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", { syncID: "old-policy", totalBatches: 1, sharePolicy: { enabled: true, revision: 2 } });
    stageSyncBatch(db, "personal", { syncID: "old-policy", sequence: 0, items: [syncItem(0, "old")] });
    startSyncSession(db, "personal", { syncID: "new-policy", totalBatches: 1, sharePolicy: { enabled: true, revision: 3 } });
    stageSyncBatch(db, "personal", { syncID: "new-policy", sequence: 0, items: [syncItem(0, "new")] });
    finalizeSyncSession(db, "personal", { syncID: "new-policy" });
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "old-policy" }), /stale-share-policy/);
    assert.equal(getItem(db, "personal", "new-0").title, "new 0");
    assert.equal(getItem(db, "personal", "old-0"), null);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("paged snapshots do not delete until the final keep set", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 1 },
      items: [
        { itemID: "a", kind: "record", recordID: "a", title: "A", body: "a", revision: 1 },
        { itemID: "b", kind: "record", recordID: "b", title: "B", body: "b", revision: 1 }
      ],
      full: false
    });
    assert.equal(searchItems(db, "personal", {}).length, 2);
    applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 1 },
      items: [{ itemID: "c", kind: "record", recordID: "c", title: "C", body: "c", revision: 1 }],
      keepIDs: ["a", "b", "c"],
      full: true
    });
    assert.equal(searchItems(db, "personal", {}).length, 3);
    applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 1 },
      items: [{ itemID: "d", kind: "record", recordID: "d", title: "D", body: "d", revision: 1 }],
      keepIDs: ["d"],
      full: true
    });
    assert.equal(searchItems(db, "personal", {}).length, 1);
    assert.equal(searchItems(db, "personal", {})[0].itemID, "d");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync rejects counts, batches and deletions above the limits without truncating", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    assert.throws(() => startSyncSession(db, "personal", { syncID: "bad-batches", totalBatches: 1_001 }), /invalid-total-batches/);
    assert.throws(() => startSyncSession(db, "personal", { syncID: "zero-batches", totalBatches: 0 }), /invalid-total-batches/);
    startSyncSession(db, "personal", { syncID: "too-many-deletions", totalBatches: 1 });
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "too-many-deletions", sequence: 0, items: [],
      deletedIDs: Array.from({ length: 501 }, (_, index) => `deleted-${index}`)
    }), /too-many-deletions/);
    cancelSyncSessions(db, "personal");

    startSyncSession(db, "personal", { syncID: "cap-5001", totalBatches: 11 });
    for (let sequence = 0; sequence < 10; sequence++) {
      stageSyncBatch(db, "personal", {
        syncID: "cap-5001", sequence,
        items: Array.from({ length: 500 }, (_, index) => syncItem(sequence * 500 + index, "cap"))
      });
    }
    assert.throws(() => stageSyncBatch(db, "personal", {
      syncID: "cap-5001", sequence: 10, items: [syncItem(5000, "cap")]
    }), /sync-too-large/);
    const staged = db.prepare("SELECT COUNT(*) AS count FROM mirror_sync_items WHERE sync_id='cap-5001'").get().count;
    assert.equal(Number(staged), 5000);
    cancelSyncSessions(db, "personal");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("empty full sync removes old mirror items and finalize is retry-safe", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    applySnapshot(db, "personal", {
      sharePolicy: { enabled: true, revision: 1 },
      items: [
        { itemID: "old-a", kind: "record", recordID: "old-a", title: "Old A", body: "a", revision: 1 },
        { itemID: "old-b", kind: "record", recordID: "old-b", title: "Old B", body: "b", revision: 1 }
      ]
    });
    startSyncSession(db, "personal", {
      syncID: "empty", totalBatches: 1,
      sharePolicy: { enabled: true, revision: 2 },
      syncedAt: "2026-12-15T00:00:00.000Z",
      expiresAt: "2099-01-01T00:00:00.000Z"
    });
    stageSyncBatch(db, "personal", { syncID: "empty", sequence: 0, items: [] });
    assert.equal(searchItems(db, "personal", {}).length, 2, "old mirror remains until finalize");
    const result = finalizeSyncSession(db, "personal", { syncID: "empty" });
    assert.equal(result.accepted, 0);
    assert.equal(result.deleted, 2);
    assert.equal(searchItems(db, "personal", {}).length, 0);
    const retry = finalizeSyncSession(db, "personal", { syncID: "empty" });
    assert.equal(retry.alreadyFinalized, true);
    assert.equal(retry.accepted, 0);
    assert.equal(retry.deleted, 2);
    const status = syncSessionStatus(db, "personal", "empty");
    assert.equal(status.finalized, true);
    assert.equal(status.result.accepted, 0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sharing can be re-enabled only with a newer revision; stale sessions cannot revive it", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", {
      syncID: "before-off", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 }
    });
    stageSyncBatch(db, "personal", { syncID: "before-off", sequence: 0, items: [syncItem(0, "old")] });
    assert.equal(finalizeSyncSession(db, "personal", { syncID: "before-off" }).accepted, 1);

    const disabled = disableSharing(db, "personal", 2);
    assert.equal(disabled.policyRevision, 2);
    assert.equal(disabled.active, false);
    const retryDisable = disableSharing(db, "personal", 2);
    assert.equal(retryDisable.policyRevision, 2, "disable retries must not advance the revision");

    startSyncSession(db, "personal", {
      syncID: "same-revision", totalBatches: 1, sharePolicy: { enabled: true, revision: 2 }
    });
    stageSyncBatch(db, "personal", { syncID: "same-revision", sequence: 0, items: [syncItem(0, "same")] });
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "same-revision" }), /sharing-disabled/);

    startSyncSession(db, "personal", {
      syncID: "stale-old", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 }
    });
    stageSyncBatch(db, "personal", { syncID: "stale-old", sequence: 0, items: [syncItem(0, "stale")] });
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "stale-old" }), /stale-share-policy/);

    startSyncSession(db, "personal", {
      syncID: "re-enabled", totalBatches: 1, sharePolicy: { enabled: true, revision: 3 },
      expiresAt: "2099-01-01T00:00:00.000Z"
    });
    stageSyncBatch(db, "personal", { syncID: "re-enabled", sequence: 0, items: [syncItem(0, "fresh")] });
    const reopened = finalizeSyncSession(db, "personal", { syncID: "re-enabled" });
    assert.equal(reopened.policyRevision, 3);
    assert.equal(workspaceStatus(db, "personal").active, true);
    assert.equal(getItem(db, "personal", "fresh-0").title, "fresh 0");

    disableSharing(db, "personal", 4);
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "re-enabled" }), /sync-not-found/);
    assert.equal(searchItems(db, "personal", {}).length, 0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("newer session wins and an older pending session cannot overwrite it", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", { syncID: "older", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 } });
    stageSyncBatch(db, "personal", { syncID: "older", sequence: 0, items: [syncItem(0, "older")] });
    startSyncSession(db, "personal", { syncID: "newer", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 } });
    stageSyncBatch(db, "personal", { syncID: "newer", sequence: 0, items: [syncItem(0, "newer")] });
    const newer = finalizeSyncSession(db, "personal", { syncID: "newer" });
    assert.equal(newer.accepted, 1);
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "older" }), /stale-sync-session/);
    assert.equal(getItem(db, "personal", "newer-0").title, "newer 0");
    assert.equal(getItem(db, "personal", "older-0"), null);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync status reports missing sequences after interrupted batches and resumes", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", { syncID: "resume-status", totalBatches: 3, sharePolicy: { enabled: true, revision: 1 } });
    stageSyncBatch(db, "personal", { syncID: "resume-status", sequence: 2, items: [syncItem(2, "resume")] });
    const status = syncSessionStatus(db, "personal", "resume-status");
    assert.equal(status.finalized, false);
    assert.deepEqual(status.receivedSequences, [2]);
    assert.deepEqual(status.missingSequences, [0, 1]);
    assert.equal(getItem(db, "personal", "resume-2"), null, "staged data is not readable");
    stageSyncBatch(db, "personal", { syncID: "resume-status", sequence: 0, items: [syncItem(0, "resume")] });
    stageSyncBatch(db, "personal", { syncID: "resume-status", sequence: 1, items: [syncItem(1, "resume")] });
    assert.equal(finalizeSyncSession(db, "personal", { syncID: "resume-status" }).accepted, 3);
    assert.equal(getItem(db, "personal", "resume-2").title, "resume 2");
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync sessions expire and are cleaned up", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", { syncID: "expire-me", totalBatches: 1 });
    stageSyncBatch(db, "personal", { syncID: "expire-me", sequence: 0, items: [syncItem(0, "expired")] });
    db.prepare("UPDATE mirror_sync_sessions SET updated_at=? WHERE sync_id='expire-me'")
      .run(new Date(Date.now() - 2 * 60 * 60_000).toISOString());
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "expire-me" }), /sync-expired|sync-not-found/);
    const count = db.prepare("SELECT COUNT(*) AS count FROM mirror_sync_items WHERE sync_id='expire-me'").get().count;
    assert.equal(Number(count), 0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("sync HTTP routes authenticate, expose status and map conflicts", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const { token } = await pair(base, db);
    const headers = { "content-type": "application/json", authorization: `Bearer ${token}` };
    const unauthorized = await fetch(`${base}/v1/mirror/sync/status?syncID=missing`);
    assert.equal(unauthorized.status, 401);
    const started = await fetch(`${base}/v1/mirror/sync/start`, {
      method: "POST", headers,
      body: JSON.stringify({ syncID: "http-sync", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 } })
    });
    assert.equal(started.status, 200);
    const batch = await fetch(`${base}/v1/mirror/sync/batch`, {
      method: "POST", headers,
      body: JSON.stringify({ syncID: "http-sync", sequence: 0, items: [syncItem(0, "http")] })
    });
    assert.equal(batch.status, 200);
    const status = await (await fetch(`${base}/v1/mirror/sync/status?syncID=http-sync`, { headers })).json();
    assert.equal(status.finalized, false);
    assert.deepEqual(status.receivedSequences, [0]);
    const finalized = await fetch(`${base}/v1/mirror/sync/finalize`, {
      method: "POST", headers, body: JSON.stringify({ syncID: "http-sync" })
    });
    assert.equal(finalized.status, 200);
    assert.equal((await finalized.json()).accepted, 1);
    const again = await fetch(`${base}/v1/mirror/sync/finalize`, {
      method: "POST", headers, body: JSON.stringify({ syncID: "http-sync" })
    });
    assert.equal((await again.json()).alreadyFinalized, true);
    const missing = await fetch(`${base}/v1/mirror/sync/finalize`, {
      method: "POST", headers, body: JSON.stringify({ syncID: "unknown" })
    });
    assert.equal(missing.status, 404);
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("delta sync updates only sent items, preserves the rest and validates its base", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    startSyncSession(db, "personal", {
      syncID: "full-1", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 }
    });
    stageSyncBatch(db, "personal", {
      syncID: "full-1", sequence: 0,
      items: [syncItem(0, "a"), syncItem(1, "b"), syncItem(2, "c")]
    });
    const full = finalizeSyncSession(db, "personal", { syncID: "full-1" });
    assert.equal(full.accepted, 3);
    assert.ok(full.generation > 0);

    assert.throws(() => startSyncSession(db, "personal", {
      syncID: "wrong-base", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 },
      mode: "delta", baseGeneration: full.generation + 100
    }), /delta-base-mismatch/);

    startSyncSession(db, "personal", {
      syncID: "delta-1", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 },
      mode: "delta", baseGeneration: full.generation
    });
    stageSyncBatch(db, "personal", {
      syncID: "delta-1", sequence: 0,
      items: [syncItem(1, "b", "changed"), syncItem(3, "d")],
      deletedIDs: ["c-2"]
    });
    const delta = finalizeSyncSession(db, "personal", { syncID: "delta-1" });
    assert.equal(delta.accepted, 2);
    assert.equal(delta.deleted, 1);
    assert.equal(getItem(db, "personal", "a-0").title, "a 0", "unsent item survives delta");
    assert.equal(getItem(db, "personal", "b-1").body, "changed");
    assert.equal(getItem(db, "personal", "c-2"), null, "explicit deletion applies");
    assert.equal(getItem(db, "personal", "d-3").title, "d 3");
    assert.equal(itemCount(db), 3);

    assert.throws(() => startSyncSession(db, "personal", {
      syncID: "stale-delta", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 },
      mode: "delta", baseGeneration: full.generation
    }), /delta-base-mismatch/);
    assert.equal(getItem(db, "personal", "stale-9"), null);

    startSyncSession(db, "personal", {
      syncID: "racing-delta", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 },
      mode: "delta", baseGeneration: delta.generation
    });
    stageSyncBatch(db, "personal", { syncID: "racing-delta", sequence: 0, items: [syncItem(9, "race")] });
    startSyncSession(db, "personal", {
      syncID: "newer-full", totalBatches: 1, sharePolicy: { enabled: true, revision: 1 }
    });
    stageSyncBatch(db, "personal", { syncID: "newer-full", sequence: 0, items: [syncItem(10, "newer")] });
    finalizeSyncSession(db, "personal", { syncID: "newer-full" });
    assert.throws(() => finalizeSyncSession(db, "personal", { syncID: "racing-delta" }), /delta-base-mismatch/);
    assert.equal(getItem(db, "personal", "race-9"), null);
    assert.equal(getItem(db, "personal", "newer-10").title, "newer 10");

    disableSharing(db, "personal", 2);
    assert.throws(() => startSyncSession(db, "personal", {
      syncID: "delta-disabled", totalBatches: 1, sharePolicy: { enabled: true, revision: 2 },
      mode: "delta", baseGeneration: delta.generation
    }), /delta-base-mismatch/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("MCP tokens are workspace-scoped and expire", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    const token = createMCPToken(db, "personal", "codex", 1);
    assert.equal(mcpTokenIsValid(db, token.token), "personal");
    assert.equal(mcpTokenIsValid(db, "x".repeat(40)), null);
    db.prepare("UPDATE mcp_tokens SET expires_at=? WHERE token_hash=?").run(
      new Date(Date.now() - 1_000).toISOString(),
      sha256(token.token)
    );
    assert.equal(mcpTokenIsValid(db, token.token), null);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("mirror snapshot is workspace-scoped and searchable", () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  try {
    applySnapshot(db, "personal", {
      syncedAt: "2026-12-14T00:00:00.000Z",
      items: [
        { itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "decision", revision: 1, payload: { date: "2026-12-14" } },
        { itemID: "summary:record-1", kind: "summary", recordID: "record-1", title: "Kickoff summary", body: "We decided to ship in May.", revision: 1 }
      ]
    });
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 2);
    assert.equal(searchItems(db, "other", { query: "Kickoff" }).length, 0);
    applySnapshot(db, "personal", { deletedIDs: ["record-1"] });
    assert.equal(searchItems(db, "personal", { query: "Kickoff" }).length, 1);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("MCP returns shared decisions, open questions and history", async () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  applySnapshot(db, "personal", {
    sharePolicy: { enabled: true, revision: 1 },
    items: [
      { itemID: "decision:1", kind: "decision", projectID: "p1", recordID: "r1",
        title: "Ship", body: "Ship in May", revision: 1, payload: { status: "active", kind: "decision" } },
      { itemID: "question:1", kind: "open_question", projectID: "p1", recordID: "r1",
        title: "Price?", body: "Price is open", revision: 1, payload: { status: "unresolved", kind: "openQuestion" } },
      { itemID: "event:1", kind: "knowledge_event", projectID: "p1", recordID: "r1",
        title: "Ship", body: "Ship in June", revision: 1,
        payload: { knowledgeKind: "decision", eventType: "updated", previousValue: "Ship in May", newValue: "Ship in June" } }
    ]
  });
  const { server } = createMCPServer({ db, workspaceId: "personal" });
  const [clientTransport, serverTransport] = InMemoryTransport.createLinkedPair();
  await server.connect(serverTransport);
  const client = new Client({ name: "test", version: "1" });
  await client.connect(clientTransport);
  try {
    const tools = await client.listTools();
    assert.ok(tools.tools.some(tool => tool.name === "get_decisions"));
    assert.ok(tools.tools.some(tool => tool.name === "get_open_questions"));
    assert.ok(tools.tools.some(tool => tool.name === "get_decision_history"));
    const decisions = JSON.parse((await client.callTool({ name: "get_decisions", arguments: {} })).content[0].text);
    assert.equal(decisions.decisions[0].body, "Ship in May");
    const questions = JSON.parse((await client.callTool({ name: "get_open_questions", arguments: {} })).content[0].text);
    assert.equal(questions.questions[0].body, "Price is open");
    const history = JSON.parse((await client.callTool({ name: "get_decision_history", arguments: {} })).content[0].text);
    assert.equal(history.events[0].payload.newValue, "Ship in June");
    await client.close();
  } finally {
    await server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("MCP exposes read-only tools over the official SDK", async () => {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  applySnapshot(db, "personal", {
    items: [{ itemID: "record-1", kind: "record", recordID: "record-1", title: "Kickoff", body: "Shared record", revision: 1 }]
  });
  const { server } = createMCPServer({ db, workspaceId: "personal" });
  assert.ok(server);
  assert.ok(typeof server.connect === "function");
  fs.rmSync(dir, { recursive: true, force: true });
});

test("agent model identifiers use the engine prefix and capabilities forward limits", async () => {
  const { AgentRegistry } = await import("../src/agents/registry.js");
  const registry = new AgentRegistry({ concurrency: 2 });
  const resolved = registry.resolve("opencode:provider/model:variant");
  assert.equal(resolved.engineID, "opencode");
  assert.equal(resolved.model, "provider/model:variant");
  const fake = {
    id: "codex", name: "Codex",
    async healthCheck() { return { available: true, reason: null, models: ["codex", "codex-mini"] }; },
    modelLimit(model) {
      return model === "codex"
        ? { contextTokens: 200000, maxOutputTokens: 32000, maxRequestBytes: 96000, source: "fixture-doc" }
        : { source: "unverified" };
    }
  };
  registry.agents.set("codex", fake);
  const caps = await registry.capabilities();
  const codex = caps.find(agent => agent.id === "codex");
  assert.equal(codex.modelLimits.codex.contextTokens, 200000);
  assert.equal(codex.modelLimits.codex.maxOutputTokens, 32000);
  assert.equal(codex.modelLimits.codex.maxRequestBytes, 96000);
  assert.equal(codex.modelLimits.codex.maxConcurrency, 2);
  assert.equal(codex.modelLimits["codex-mini"].contextTokens, null);
  assert.equal(codex.modelLimits["codex-mini"].source, "unverified");
});

test("Claude stream parser records partial/final text and actual CLI model", async () => {
  const { parseClaudeStream } = await import("../src/agents/claude.js");
  const stdout = [
    JSON.stringify({ type: "system", subtype: "init", model: "claude-sonnet-5" }),
    JSON.stringify({ type: "stream_event", event: { delta: { type: "text_delta", text: "par" } } }),
    JSON.stringify({ type: "stream_event", event: { delta: { type: "text_delta", text: "tial" } } }),
    JSON.stringify({ type: "result", subtype: "success", result: "final answer", is_error: false, usage: { input_tokens: 3 } })
  ].join("\n");
  const parsed = parseClaudeStream(stdout);
  assert.equal(parsed.text, "final answer");
  assert.equal(parsed.actualModel, "claude-sonnet-5");
  assert.equal(parsed.usage.input_tokens, 3);
  const fallback = parseClaudeStream([
    JSON.stringify({ type: "stream_event", event: { delta: { type: "text_delta", text: "部分回答" } } })
  ].join("\n"));
  assert.equal(fallback.text, "部分回答");
});

test("paired command fixtures: OpenCode-only, Codex-only, Claude-only without real AI", async () => {
  const fs = await import("node:fs");
  const os = await import("node:os");
  const path = await import("node:path");
  const { OpenCodeAgent } = await import("../src/agents/opencode.js");
  const { CodexAgent } = await import("../src/agents/codex.js");
  const { ClaudeCodeAgent } = await import("../src/agents/claude.js");
  const root = tempDirectory();
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  const write = (name, body) => {
    const file = path.join(bin, name);
    fs.writeFileSync(file, `#!/bin/sh\n${body}\n`, { mode: 0o755 });
  };
  write("codex", 'if [ "$1" = "login" ]; then echo "Logged in"; exit 0; fi; exit 1');
  write("claude", 'exit 0');
  const models = Array.from({ length: 45 }, (_, index) => `fixture/model-${String(index).padStart(2, "0")}`).join("\n");
  write("opencode", `cat <<'MODELS'\n${models}\nMODELS`);
  const oldPath = process.env.PATH;
  const oldKey = process.env.ANTHROPIC_API_KEY;
  process.env.PATH = `${bin}${path.delimiter}${oldPath || ""}`;
  process.env.ANTHROPIC_API_KEY = "fixture-key-never-shown";
  try {
    const opencode = await new OpenCodeAgent().healthCheck();
    assert.equal(opencode.available, true);
    assert.equal(opencode.models.length, 45);
    assert.equal(opencode.models[44], "fixture/model-44");
    const codex = await new CodexAgent({}).healthCheck();
    assert.equal(codex.available, true);
    assert.deepEqual(codex.models, ["codex"]);
    const claude = await new ClaudeCodeAgent().healthCheck();
    assert.equal(claude.available, true);
    assert.deepEqual(claude.models, ["fable", "opus", "sonnet", "haiku"]);
    assert.equal(new OpenCodeAgent().modelLimit().maxRequestBytes, 96000);
  } finally {
    process.env.PATH = oldPath;
    if (oldKey === undefined) delete process.env.ANTHROPIC_API_KEY;
    else process.env.ANTHROPIC_API_KEY = oldKey;
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test("Codex config only accepts validated model and reasoning values", async () => {
  const { bridgeConfig } = await import("../src/config.js");
  const oldEnv = { ...process.env };
  const oldDir = process.env.MEMORA_BRIDGE_DIR;
  const dir = tempDirectory();
  process.env.MEMORA_BRIDGE_DIR = dir;
  process.env.MEMORA_BRIDGE_CODEX_MODEL = "--dangerously-bypass";
  process.env.MEMORA_BRIDGE_CODEX_REASONING = "high";
  try {
    const config = bridgeConfig();
    assert.equal(config.codexModel, "");
    assert.equal(config.codexReasoningEffort, "high");
    fs.writeFileSync(path.join(dir, "config.json"), JSON.stringify({ codex: { model: "gpt-5-codex", reasoningEffort: "medium" } }));
    delete process.env.MEMORA_BRIDGE_CODEX_MODEL;
    delete process.env.MEMORA_BRIDGE_CODEX_REASONING;
    const stored = bridgeConfig();
    assert.equal(stored.codexModel, "gpt-5-codex");
    assert.equal(stored.codexReasoningEffort, "medium");
  } finally {
    Object.keys(process.env).forEach(key => { delete process.env[key]; });
    Object.assign(process.env, oldEnv);
    if (oldDir === undefined) delete process.env.MEMORA_BRIDGE_DIR;
    else process.env.MEMORA_BRIDGE_DIR = oldDir;
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("local pairing QR codes rotate and HTTP never issues them", async () => {
  const { server, base, db, dir } = await startTestBridge();
  try {
    const first = startPairing(db, { deviceName: "Memora", workspaceId: "personal" });
    const second = startPairing(db, { deviceName: "Memora", workspaceId: "personal" });
    assert.notEqual(first.code, second.code);
    assert.equal(first.code.length, 8);
    const issued = await fetch(`${base}/v1/pairing/start`, { method: "POST" });
    assert.equal(issued.status, 401);
    const { token } = await pair(base, db);
    const issuedAuthenticated = await fetch(`${base}/v1/pairing/start`, {
      method: "POST", headers: { authorization: `Bearer ${token}` }
    });
    assert.equal(issuedAuthenticated.status, 404);
  } finally {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("autostart commands work with temporary HOME and preserve PATH without secrets", async (t) => {
  if (process.platform !== "darwin") {
    t.skip("macOS LaunchAgents/launchctl are available only on darwin");
    return;
  }
  const { spawnSync } = await import("node:child_process");
  const fs = await import("node:fs");
  const os = await import("node:os");
  const path = await import("node:path");
  const home = fs.mkdtempSync(path.join(os.tmpdir(), "memora-autostart-"));
  const bin = path.join(home, "bin");
  fs.mkdirSync(bin);
  const log = path.join(home, "launchctl.log");
  fs.writeFileSync(path.join(bin, "launchctl"), `#!/bin/sh\necho "$@" >> "${log}"\nexit 0\n`, { mode: 0o755 });
  const main = path.resolve("src/main.js");
  const env = {
    ...process.env,
    HOME: home,
    PATH: `${bin}${path.delimiter}${process.env.PATH || ""}`,
    MEMORA_BRIDGE_DIR: path.join(home, "state"),
    ANTHROPIC_API_KEY: "must-never-enter-plist"
  };
  const run = action => spawnSync(process.execPath, [main, "autostart", action], { encoding: "utf8", env });
  try {
    const initial = run("status");
    assert.equal(initial.status, 0, initial.stderr);
    assert.match(initial.stdout, /設定されていません/);
    const installed = run("install");
    assert.equal(installed.status, 0, installed.stderr);
    const plist = path.join(home, "Library", "LaunchAgents", "app.memora.bridge.plist");
    assert.ok(fs.existsSync(plist));
    const contents = fs.readFileSync(plist, "utf8");
    assert.match(contents, /<key>EnvironmentVariables<\/key>/);
    assert.match(contents, /<key>PATH<\/key>/);
    assert.ok(contents.includes(bin));
    assert.ok(!contents.includes("must-never-enter-plist"));
    assert.match(fs.readFileSync(log, "utf8"), /bootstrap gui\/\d+/);
    const status = run("status");
    assert.equal(status.status, 0, status.stderr);
    assert.match(status.stdout, /設定ファイル/);
    const removed = run("uninstall");
    assert.equal(removed.status, 0, removed.stderr);
    assert.ok(!fs.existsSync(plist));
    assert.match(fs.readFileSync(log, "utf8"), /bootout gui\/\d+/);
  } finally {
    fs.rmSync(home, { recursive: true, force: true });
  }
});

test("OpenCode verbose limits are forwarded only when the CLI reports them", async () => {
  const { OpenCodeAgent, parseOpenCodeModels } = await import("../src/agents/opencode.js");
  const parsed = parseOpenCodeModels(JSON.stringify({
    models: [{ id: "provider/alpha", limit: { context: 128000, output: 8192 } }]
  }));
  assert.deepEqual(parsed.models, ["provider/alpha"]);
  assert.deepEqual(parsed.limits["provider/alpha"], { contextTokens: 128000, maxOutputTokens: 8192 });
  const plain = parseOpenCodeModels("provider/alpha\nprovider/beta\n");
  assert.deepEqual(plain.models, ["provider/alpha", "provider/beta"]);
  assert.deepEqual(plain.limits, {});

  const fs = await import("node:fs");
  const os = await import("node:os");
  const path = await import("node:path");
  const root = tempDirectory();
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  const write = (name, body) => {
    const file = path.join(bin, name);
    fs.writeFileSync(file, `#!/bin/sh\n${body}\n`, { mode: 0o755 });
  };
  const oldPath = process.env.PATH;
  process.env.PATH = `${bin}${path.delimiter}${oldPath || ""}`;
  try {
    write("opencode", `if [ "$2" = "--verbose" ]; then
  printf '%s\\n' '{"id":"provider/alpha","limit":{"context":128000,"output":8192}}'
else
  exit 1
fi`);
    const agent = new OpenCodeAgent();
    const health = await agent.healthCheck();
    assert.equal(health.available, true);
    assert.deepEqual(health.models, ["provider/alpha"]);
    // Limits are fetched separately from healthCheck.
    await agent.refreshModelLimits({ force: false });
    const limit = agent.modelLimit("provider/alpha");
    assert.equal(limit.contextTokens, 128000);
    assert.equal(limit.maxOutputTokens, 8192);
    assert.equal(limit.maxRequestBytes, 96000);
    assert.equal(limit.source, "opencode-cli");

    // The installed v2.6.5 rejects --verbose: fall back to the plain list with
    // null context/output limits.
    write("opencode", `if [ "$2" = "--verbose" ]; then echo "Unrecognized flag: --verbose" >&2; exit 1; fi
printf 'provider/alpha\\nprovider/beta\\n'`);
    const fallback = new OpenCodeAgent();
    const fallbackHealth = await fallback.healthCheck();
    assert.equal(fallbackHealth.available, true);
    assert.deepEqual(fallbackHealth.models, ["provider/alpha", "provider/beta"]);
    await fallback.refreshModelLimits({ force: false });
    const unknown = fallback.modelLimit("provider/alpha");
    assert.equal(unknown.contextTokens, null);
    assert.equal(unknown.maxOutputTokens, null);
    assert.equal(unknown.maxRequestBytes, 96000);
  } finally {
    process.env.PATH = oldPath;
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test("OpenCode v2 API fixture supplies measured limits only for listed models", async () => {
  const { OpenCodeAgent, parseOpenCodeApiModels, parseOpenCodeModels } = await import("../src/agents/opencode.js");
  const fixturePath = new URL("./fixtures/opencode-models-v2.6.5.json", import.meta.url);
  const fixture = JSON.parse(fs.readFileSync(fixturePath, "utf8"));
  const parsed = parseOpenCodeApiModels(JSON.stringify(fixture));
  assert.equal(parsed.valid, true);
  assert.equal(Object.keys(parsed.limits).length, fixture.data.length);
  assert.deepEqual(parsed.limits["opencode-go/deepseek-v4.1-flash"], { contextTokens: 1000000, maxOutputTokens: 384000 });
  assert.deepEqual(parsed.limits["opencode/big-pickle"], { contextTokens: 160000, maxOutputTokens: 32000 });
  assert.deepEqual(parsed.limits["opencode/flint-v1.1-free"], { contextTokens: 262144, maxOutputTokens: 262144 });

  const shaped = parseOpenCodeApiModels(JSON.stringify({ data: [
    { id: "small", providerID: "p", enabled: true, limit: { context: 200000, input: 150000, output: 32000 } },
    { id: "zero", providerID: "p", enabled: true, limit: { context: 0, output: 0 } },
    { id: "missing", providerID: "p", enabled: true, limit: { context: 100000 } },
    { id: "disabled", providerID: "p", enabled: false, limit: { context: 100000, output: 10000 } },
    { id: "bad", providerID: "p", enabled: true, limit: { context: -5, output: "NaN" } }
  ] }));
  assert.deepEqual(shaped.limits, {
    "p/small": { contextTokens: 150000, maxOutputTokens: 32000 },
    "p/missing": { contextTokens: 100000 }
  });

  // V1 prints an ID line followed by a pretty-printed JSON object per model.
  const v1 = parseOpenCodeModels([
    "provider/alpha",
    "{",
    '  "id": "provider/alpha",',
    '  "providerID": "provider",',
    '  "limit": {',
    '    "context": 200000,',
    '    "input": 150000,',
    '    "output": 32000',
    "  }",
    "}",
    "provider/beta",
    "{",
    '  "limit": {',
    '    "context": 0,',
    '    "output": 8192',
    "  }",
    "}"
  ].join("\n"));
  assert.deepEqual(v1.models, ["provider/alpha", "provider/beta"]);
  assert.deepEqual(v1.limits["provider/alpha"], { contextTokens: 150000, maxOutputTokens: 32000 });
  assert.deepEqual(v1.limits["provider/beta"], { maxOutputTokens: 8192 });

  const root = tempDirectory();
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  const listed = fixture.data.map(entry => `${entry.providerID}/${entry.id}`)
    .filter(id => id !== "opencode-go/subq-savant-1.5");
  listed.push("opencode-go/listed-without-api");
  const script = `#!/bin/sh
if [ "$1" = "service" ] && [ "$2" = "status" ]; then
  echo "http://127.0.0.1:9"
  exit 0
fi
if [ "$1" = "api" ]; then
  cat <<'JSON'
${JSON.stringify(fixture)}
JSON
  exit 0
fi
if [ "$1" = "models" ] && [ "$2" = "--verbose" ]; then exit 1; fi
if [ "$1" = "models" ]; then
  cat <<'MODELS'
${listed.join("\n")}
MODELS
  exit 0
fi
exit 1
`;
  const file = path.join(bin, "opencode");
  fs.writeFileSync(file, script, { mode: 0o755 });
  const oldPath = process.env.PATH;
  process.env.PATH = `${bin}${path.delimiter}${oldPath || ""}`;
  try {
    const agent = new OpenCodeAgent();
    const health = await agent.healthCheck();
    assert.equal(health.available, true);
    assert.deepEqual(health.models, listed);
    await agent.refreshModelLimits({ force: false });
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").maxOutputTokens, 384000);
    assert.equal(agent.modelLimit("opencode/big-pickle").contextTokens, 160000);
    assert.equal(agent.modelLimit("opencode-go/subq-savant-1.5").contextTokens, null);
    assert.equal(agent.modelLimit("opencode-go/listed-without-api").maxOutputTokens, null);
    assert.equal(agent.modelLimits["opencode-go/subq-savant-1.5"], undefined);
  } finally {
    process.env.PATH = oldPath;
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test("OpenCode temporary loopback server supplies V2 limits when no service runs and is stopped", async () => {
  const { OpenCodeAgent } = await import("../src/agents/opencode.js");
  const fixturePath = new URL("./fixtures/opencode-models-v2.6.5.json", import.meta.url);
  const fixture = JSON.parse(fs.readFileSync(fixturePath, "utf8"));
  const models = fixture.data.map(entry => `${entry.providerID}/${entry.id}`);
  const root = tempDirectory();
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  const pidFile = path.join(root, "server.pid");
  const argsFile = path.join(root, "server.args");
  const script = `#!/usr/bin/env node
const fs = require("node:fs");
const http = require("node:http");
const fixture = ${JSON.stringify(fixture)};
const args = process.argv.slice(2);
const command = args[0];
if (command === "models") {
  if (args[1] === "--verbose") process.exit(1);
  process.stdout.write(${JSON.stringify(models.join("\n") + "\n")});
  process.exit(0);
}
if (command === "service" && args[1] === "status") {
  process.stdout.write("stopped\\n");
  process.exit(0);
}
if (command === "serve") {
  fs.writeFileSync(${JSON.stringify(argsFile)}, args.join(" "));
  const hostIndex = args.indexOf("--hostname");
  const portIndex = args.indexOf("--port");
  if (hostIndex < 0 || args[hostIndex + 1] !== "127.0.0.1" || portIndex < 0) process.exit(9);
  const port = Number(args[portIndex + 1]);
  const server = http.createServer((req, res) => {
    if (req.url === "/api/model") {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify(fixture));
    } else {
      res.writeHead(404); res.end();
    }
  });
  server.listen(port, "127.0.0.1", () => {
    fs.writeFileSync(${JSON.stringify(pidFile)}, String(process.pid));
  });
  process.on("SIGTERM", () => server.close(() => process.exit(0)));
  return;
}
if (command === "api") {
  const serverIndex = args.indexOf("--server");
  if (serverIndex < 0 || !args[serverIndex + 1].startsWith("http://127.0.0.1:")) process.exit(8);
  process.stdout.write(JSON.stringify(fixture));
  process.exit(0);
}
process.exit(1);
`;
  const file = path.join(bin, "opencode");
  fs.writeFileSync(file, script, { mode: 0o755 });
  const oldPath = process.env.PATH;
  process.env.PATH = `${bin}${path.delimiter}${oldPath || ""}`;
  let pid = null;
  try {
    const agent = new OpenCodeAgent();
    const health = await agent.healthCheck();
    assert.equal(health.available, true);
    assert.equal(health.models.length, fixture.data.length);
    await agent.refreshModelLimits({ force: false });
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);
    assert.match(fs.readFileSync(argsFile, "utf8"), /--hostname 127\.0\.0\.1 --port \d+/);
    pid = Number(fs.readFileSync(pidFile, "utf8"));
    assert.ok(Number.isInteger(pid) && pid > 0);
    await new Promise(resolve => setTimeout(resolve, 100));
    let alive = true;
    try { process.kill(pid, 0); } catch { alive = false; }
    assert.equal(alive, false, "temporary OpenCode server must be stopped");
  } finally {
    process.env.PATH = oldPath;
    if (pid) { try { process.kill(pid, "SIGKILL"); } catch {} }
    fs.rmSync(root, { recursive: true, force: true });
  }
});


test("OpenCode limits cache avoids the temporary server on later requests and refreshes only when required", async () => {
  const { OpenCodeAgent } = await import("../src/agents/opencode.js");
  const fake = openCodeLimitsFixture();
  let clock = 1_700_000_000_000;
  const oldPath = process.env.PATH;
  process.env.PATH = `${fake.bin}${path.delimiter}${oldPath || ""}`;
  try {
    fake.writeState({ version: "opencode v2.6.5", fixture: fake.fixture, fail: false, delayMs: 0 });
    const agent = new OpenCodeAgent({ cacheDir: fake.cacheDir, now: () => clock });
    const health = await agent.healthCheck();
    assert.equal(health.available, true);
    assert.equal(health.models.length, fake.fixture.data.length);
    await agent.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 1);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);
    assert.ok(fs.existsSync(path.join(fake.cacheDir, "opencode-model-limits.json")));

    // A second request in the same process must use the cached limits.
    agent.cachedHealth = null;
    await agent.healthCheck();
    await agent.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 1);

    // A restarted agent loads the 24-hour cache and old limits immediately.
    clock += 60_000;
    const restarted = new OpenCodeAgent({ cacheDir: fake.cacheDir, now: () => clock });
    assert.equal(restarted.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);
    await restarted.healthCheck();
    await restarted.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 1);

    // A changed model list refreshes even inside 24 hours.
    const modelChanged = structuredClone(fake.fixture);
    modelChanged.data.push({
      id: "new-model", providerID: "opencode", enabled: true,
      limit: { context: 32000, output: 4096 }
    });
    fake.writeState({ version: "opencode v2.6.5", fixture: modelChanged });
    restarted.cachedHealth = null;
    const modelHealth = await restarted.healthCheck();
    assert.equal(modelHealth.models.length, fake.fixture.data.length + 1);
    await restarted.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 2);
    assert.equal(restarted.modelLimit("opencode/new-model").contextTokens, 32000);

    // A changed OpenCode version refreshes inside 24 hours without dropping
    // previously cached limits for other models.
    const versionChanged = structuredClone(modelChanged);
    versionChanged.data.find(entry => entry.id === "deepseek-v4.1-flash").limit.context = 900000;
    fake.writeState({ version: "opencode v2.6.6", fixture: versionChanged });
    restarted.cachedHealth = null;
    await restarted.healthCheck();
    await restarted.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 3);
    assert.equal(restarted.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 900000);

    // Still fresh after 23 hours, expired after 24 hours.
    clock += 23 * 60 * 60_000;
    restarted.cachedHealth = null;
    await restarted.healthCheck();
    await restarted.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 3);
    clock += 2 * 60 * 60_000;
    restarted.cachedHealth = null;
    await restarted.healthCheck();
    await restarted.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 4);

    // Manual refresh fetches immediately even inside the cache window.
    const manuallyUpdated = structuredClone(versionChanged);
    manuallyUpdated.data.find(entry => entry.id === "deepseek-v4.1-flash").limit.context = 800000;
    fake.writeState({ version: "opencode v2.6.6", fixture: manuallyUpdated });
    assert.equal(await restarted.refreshModelLimits({ force: true }), true);
    assert.equal(fake.serveStarts(), 5);
    assert.equal(restarted.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 800000);
  } finally {
    process.env.PATH = oldPath;
    fake.cleanup();
  }
});

test("OpenCode limit refresh keeps prior limits, runs one at a time, and spaces failures by 30 minutes", async () => {
  const { OpenCodeAgent } = await import("../src/agents/opencode.js");
  const fake = openCodeLimitsFixture();
  let clock = 1_700_000_000_000;
  const oldPath = process.env.PATH;
  process.env.PATH = `${fake.bin}${path.delimiter}${oldPath || ""}`;
  try {
    fake.writeState({ version: "opencode v2.6.5", fixture: fake.fixture, fail: false, delayMs: 0 });
    const agent = new OpenCodeAgent({ cacheDir: fake.cacheDir, now: () => clock });
    await agent.healthCheck();
    await agent.refreshModelLimits({ force: false });
    assert.equal(fake.serveStarts(), 1);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);

    // A failed refresh keeps the old limits and waits 30 minutes before retry.
    fake.writeState({ version: "opencode v2.6.6", fail: true, delayMs: 0 });
    agent.cachedHealth = null;
    await agent.healthCheck();
    assert.equal(await agent.refreshModelLimits({ force: false }), false);
    assert.equal(fake.serveStarts(), 2);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 1000000);

    clock += 29 * 60_000;
    agent.cachedHealth = null;
    await agent.healthCheck();
    assert.equal(await agent.refreshModelLimits({ force: false }), false);
    assert.equal(fake.serveStarts(), 2, "failure cooldown must prevent another temporary server");

    clock += 2 * 60_000;
    const retried = structuredClone(fake.fixture);
    retried.data.find(entry => entry.id === "deepseek-v4.1-flash").limit.context = 900000;
    fake.writeState({ version: "opencode v2.6.6", fixture: retried, fail: false, delayMs: 0 });
    agent.cachedHealth = null;
    await agent.healthCheck();
    assert.equal(await agent.refreshModelLimits({ force: false }), true);
    assert.equal(fake.serveStarts(), 3);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 900000);

    // During a slow refresh old limits stay available and concurrent callers
    // share one refresh and one temporary server.
    const slow = structuredClone(retried);
    slow.data.find(entry => entry.id === "deepseek-v4.1-flash").limit.context = 800000;
    fake.writeState({ version: "opencode v2.6.7", fixture: slow, fail: false, delayMs: 600 });
    agent.cachedHealth = null;
    await agent.healthCheck();
    const pending = agent.refreshModelLimits({ force: false });
    const concurrent = agent.refreshModelLimits({ force: true });
    let settled = false;
    void pending.then(() => { settled = true; });
    assert.equal(settled, false, "healthCheck must return before limit retrieval finishes");
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 900000);
    assert.equal(await pending, true);
    assert.equal(await concurrent, true);
    assert.equal(fake.serveStarts(), 4);
    assert.equal(agent.modelLimit("opencode-go/deepseek-v4.1-flash").contextTokens, 800000);
  } finally {
    process.env.PATH = oldPath;
    fake.cleanup();
  }
});

test("claude-key set prompts hidden on a TTY and never passes the key in argv", async (t) => {
  if (process.platform !== "darwin") {
    t.skip("Claude key storage through macOS Keychain/security(1) requires darwin");
    return;
  }
  const { EventEmitter } = await import("node:events");
  const { spawn } = await import("node:child_process");
  const { promptHiddenKey, readClaudeKeyForSave, saveClaudeKey } = await import("../src/claudeKey.js");

  class FakeTTY extends EventEmitter {
    constructor() { super(); this.isTTY = true; this.isRaw = false; this.rawModes = []; this.resumed = false; }
    setRawMode(value) { this.isRaw = value; this.rawModes.push(value); }
    setEncoding() {}
    resume() { this.resumed = true; }
    pause() { this.resumed = false; }
  }
  const input = new FakeTTY();
  const output = { isTTY: true, written: "", write(text) { this.written += text; } };
  const pending = promptHiddenKey({ input, output });
  input.emit("data", "sk-ant-");
  input.emit("data", "secre");
  input.emit("data", "\u007fet\r");
  assert.equal(await pending, "sk-ant-secret");
  assert.equal(input.rawModes[0], true);
  assert.equal(input.rawModes.at(-1), false);
  assert.ok(!output.written.includes("secret"), "typed key must not be echoed");
  assert.match(output.written, /表示されません/);

  const cancelInput = new FakeTTY();
  const cancelOutput = { isTTY: true, written: "", write(text) { this.written += text; } };
  const cancelPending = promptHiddenKey({ input: cancelInput, output: cancelOutput });
  cancelInput.emit("data", "\u0003");
  await assert.rejects(cancelPending, /キャンセル/);
  assert.equal(cancelInput.rawModes.at(-1), false);
  await assert.rejects(readClaudeKeyForSave({ env: {}, input: { isTTY: false }, output: { isTTY: false } }), /ANTHROPIC_API_KEY/);
  assert.equal(await readClaudeKeyForSave({ env: { ANTHROPIC_API_KEY: " env-key " }, input: { isTTY: false }, output: { isTTY: false } }), "env-key");

  const root = tempDirectory();
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  const state = path.join(root, "state");
  fs.mkdirSync(state);
  const security = path.join(bin, "security");
  fs.writeFileSync(security, `#!/bin/sh
if [ "$1" = "-i" ]; then
  printf '%s' "$*" > "$STATE_DIR/args.txt"
  cat > "$STATE_DIR/stdin.txt"
  exit 0
fi
if [ "$1" = "find-generic-password" ]; then
  printf 'stored-key'
  exit 0
fi
exit 1
`, { mode: 0o755 });
  const env = { ...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH || ""}`, STATE_DIR: state };
  try {
    const secret = "sk-ant-test-secret";
    await saveClaudeKey({ key: secret, platform: "darwin", env });
    assert.equal(fs.readFileSync(path.join(state, "args.txt"), "utf8"), "-i");
    const stdin = fs.readFileSync(path.join(state, "stdin.txt"), "utf8");
    assert.match(stdin, /^add-generic-password -U -a anthropic-api-key -s app\.memora\.bridge\.claude -X /);
    assert.ok(stdin.includes(Buffer.from(secret, "utf8").toString("hex")));
    assert.ok(!stdin.includes(secret), "key must be hex-encoded, not raw");
    assert.ok(!fs.readFileSync(security, "utf8").includes(secret));

    const result = await new Promise(resolve => {
      const child = spawn(process.execPath, ["src/main.js", "claude-key", "set"], {
        cwd: new URL("..", import.meta.url).pathname, env: { ...env, ANTHROPIC_API_KEY: secret }
      });
      let out = "", err = "";
      child.stdout.on("data", chunk => { out += chunk; });
      child.stderr.on("data", chunk => { err += chunk; });
      child.on("close", code => resolve({ code, out, err }));
    });
    assert.equal(result.code, 0, result.err);
    assert.match(result.out, /Keychainに保存しました/);
    assert.ok(!result.out.includes(secret) && !result.err.includes(secret));
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});
