import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import assert from "node:assert/strict";
import { openDatabase } from "../src/db.js";
import { finalizeSyncSession, stageSyncBatch, startSyncSession } from "../src/sync.js";
import { createMCPServer } from "../src/mcp/server.js";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";

const snapshotsPath = process.argv[2];
if (!snapshotsPath) {
  console.error("usage: node snapshot-mcp-check.mjs <snapshots.json>");
  process.exit(2);
}
const scenarios = JSON.parse(fs.readFileSync(snapshotsPath, "utf8"));
assert.ok(scenarios.length >= 10, "expected production snapshot scenarios");

for (const scenario of scenarios) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "memora-snapshot-mcp-"));
  const db = openDatabase(path.join(dir, "bridge.sqlite"));
  const { server } = createMCPServer({ db, workspaceId: "personal" });
  const [clientTransport, serverTransport] = InMemoryTransport.createLinkedPair();
  await server.connect(serverTransport);
  const client = new Client({ name: "snapshot-check", version: "1" });
  await client.connect(clientTransport);
  try {
    const snapshot = scenario.snapshot;
    const items = snapshot.items ?? [];
    const deletedIDs = snapshot.deletedIDs ?? [];
    const totalBatches = Math.max(1, Math.ceil(items.length / 500), Math.ceil(deletedIDs.length / 500));
    startSyncSession(db, "personal", {
      syncID: `snapshot-${scenario.name}`,
      totalBatches,
      syncedAt: snapshot.syncedAt,
      expiresAt: snapshot.expiresAt,
      sharePolicy: snapshot.sharePolicy
    });
    for (let sequence = 0; sequence < totalBatches; sequence++) {
      const batchItems = items.slice(sequence * 500, (sequence + 1) * 500);
      const batchDeleted = deletedIDs.slice(sequence * 500, (sequence + 1) * 500);
      stageSyncBatch(db, "personal", {
        syncID: `snapshot-${scenario.name}`, sequence, items: batchItems, deletedIDs: batchDeleted
      });
    }
    const result = finalizeSyncSession(db, "personal", { syncID: `snapshot-${scenario.name}` });
    assert.equal(result.accepted, items.length, `${scenario.name}: accepted count`);

    const responses = [];
    async function call(name, args) {
      const response = await client.callTool({ name, arguments: args });
      const text = response.content?.[0]?.text ?? "";
      responses.push(text);
      try { return JSON.parse(text); } catch { return { raw: text }; }
    }
    const allByID = new Map(items.map(item => [item.itemID, item]));

    for (const required of scenario.requiredItems ?? []) {
      const item = allByID.get(required.itemID);
      assert.ok(item, `${scenario.name}: required item exists in snapshot: ${required.itemID}`);
      let found = null;
      switch (item.kind) {
        case "record":
          found = await call("get_record", { recordID: item.recordID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_record ${item.itemID}`);
          break;
        case "summary":
          found = await call("get_summary", { recordID: item.recordID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_summary ${item.itemID}`);
          break;
        case "transcript":
          found = await call("get_transcript", { recordID: item.recordID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_transcript ${item.itemID}`);
          break;
        case "note":
          found = await call("get_note", { recordID: item.recordID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_note ${item.itemID}`);
          break;
        case "document":
          found = await call("get_document", { documentID: item.itemID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_document ${item.itemID}`);
          break;
        case "source":
          found = await call("get_source", { sourceID: item.itemID });
          assert.equal(found.itemID, item.itemID, `${scenario.name}: get_source ${item.itemID}`);
          break;
        case "task":
          found = (await call("get_tasks", { includeCompleted: true, limit: 100 })).tasks.find(value => value.itemID === item.itemID);
          break;
        case "person":
          found = (await call("search_people", { limit: 50 })).people.find(value => value.itemID === item.itemID);
          break;
        case "knowledge":
          found = (await call("search_knowledge", { limit: 50 })).knowledge.find(value => value.itemID === item.itemID);
          break;
        case "decision":
          found = (await call("get_decisions", { limit: 50 })).decisions.find(value => value.itemID === item.itemID);
          if (!found) {
            found = (await call("search_knowledge", { limit: 50 })).knowledge.find(value => value.itemID === item.itemID);
          }
          break;
        case "open_question":
          found = (await call("get_open_questions", { limit: 50 })).questions.find(value => value.itemID === item.itemID);
          break;
        case "knowledge_event":
          found = (await call("get_decision_history", { limit: 100 })).events.find(value => value.itemID === item.itemID);
          break;
        case "evidence":
          found = (await call("get_record_evidence", { recordID: item.recordID, limit: 100 }))
            .evidence.find(value => value.itemID === item.itemID);
          if (!found) {
            found = (await call("get_record_evidence", { recordID: item.recordID.split(":")[1], limit: 100 }))
              .evidence.find(value => value.itemID === item.itemID);
          }
          break;
        case "project":
          found = (await call("list_projects", { limit: 50 })).projects.find(value => value.itemID === item.itemID);
          break;
        default:
          assert.fail(`${scenario.name}: unhandled required kind ${item.kind}`);
      }
      assert.ok(found, `${scenario.name}: MCP did not return required ${item.kind} ${item.itemID}`);
    }

    const status = await call("get_memory_status", {});
    assert.equal(status.active, true, `${scenario.name}: mirror active`);
    assert.equal(status.items, items.length, `${scenario.name}: mirror item count`);

    const combined = responses.join("\n");
    for (const forbidden of scenario.forbidden ?? []) {
      assert.ok(!combined.includes(forbidden), `${scenario.name}: MCP leaked forbidden item ${forbidden}`);
    }
    for (const value of scenario.forbiddenStrings ?? []) {
      assert.ok(!combined.includes(value), `${scenario.name}: MCP leaked forbidden string ${value}`);
    }
  } finally {
    await client.close();
    await server.close();
    db.close();
    fs.rmSync(dir, { recursive: true, force: true });
  }
  console.log(`snapshot ${scenario.name}: MCP verified`);
}
console.log(`SnapshotMCPChecks: ${scenarios.length} production snapshots verified through MCP responses`);
