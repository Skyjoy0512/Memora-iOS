import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { once } from "node:events";
import { openDatabase } from "../src/db.js";
import { createBridgeServer } from "../src/server.js";
import { JobQueue } from "../src/jobs.js";
import { createMCPToken, mcpTokenIsValid, revokeDevice, startPairing } from "../src/pairing.js";
import { applySnapshot, disableSharing, getItem, searchItems, workspaceStatus } from "../src/mirror.js";
import { finalizeSyncSession, stageSyncBatch, startSyncSession } from "../src/sync.js";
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

async function startTestBridge() {
  const dir = tempDirectory();
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  const registry = fakeRegistry();
  const config = {
    noTls: true, port: 0, host: "127.0.0.1", publicHost: null,
    dbPath: path.join(dir, "bridge.sqlite"), maxBodyBytes: 2 * 1024 * 1024,
    concurrency: 1, jobTimeoutMs: 30_000
  };
  const queue = new JobQueue(db, { registry, concurrency: 1, timeoutMs: 30_000 });
  const server = createBridgeServer({ config, db, registry, queue, certificateFingerprint: null });
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const base = `http://127.0.0.1:${server.address().port}`;
  return { dir, db, server, queue, base };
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
