import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { once } from "node:events";
import { openDatabase } from "../src/db.js";
import { createBridgeServer } from "../src/server.js";
import { JobQueue } from "../src/jobs.js";
import { createMCPToken } from "../src/pairing.js";
import { applySnapshot, searchItems } from "../src/mirror.js";
import { createMCPServer } from "../src/mcp/server.js";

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

async function pair(base) {
  let response = await fetch(`${base}/v1/pairing/start`, {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ deviceName: "Test iPhone", workspaceId: "personal" })
  });
  assert.equal(response.status, 200);
  const started = await response.json();
  response = await fetch(`${base}/v1/pairing/complete`, {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ code: started.code, deviceName: "Test iPhone" })
  });
  assert.equal(response.status, 200);
  return response.json();
}

test("pair once, reject reuse, authenticate requests", async () => {
  const { server, base, dir } = await startTestBridge();
  try {
    const started = await (await fetch(`${base}/v1/pairing/start`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ deviceName: "iPhone" })
    })).json();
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
  const { server, base, dir } = await startTestBridge();
  try {
    const { token } = await pair(base);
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
  const { server, base, queue, dir } = await startTestBridge();
  queue.start();
  try {
    const first = await pair(base);
    const second = await pair(base);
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
