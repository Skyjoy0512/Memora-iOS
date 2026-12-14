#!/usr/bin/env node
import os from "node:os";
import process from "node:process";
import qrcode from "qrcode-terminal";
import { bridgeConfig, BRIDGE_VERSION } from "./config.js";
import { openDatabase } from "./db.js";
import { AgentRegistry } from "./agents/registry.js";
import { JobQueue } from "./jobs.js";
import { createBridgeServer } from "./server.js";
import { ensureCertificate, certificateFingerprint } from "./security/tls.js";
import { createMCPToken, mcpTokenIsValid, startPairing } from "./pairing.js";
import { runMCP } from "./mcp/server.js";

// The Bridge state contains a device token hash, MCP token hashes and mirrored
// content. Keep every file it creates private to this OS user.
process.umask(0o077);
const command = process.argv[2] || "serve";
const config = bridgeConfig();

if (command === "version" || command === "--version") {
  console.log(BRIDGE_VERSION);
  process.exit(0);
}

if (command === "serve") {
  if (!config.noTls) ensureCertificate(config);
  const fingerprint = config.noTls ? null : certificateFingerprint(config.certPath);
  const db = openDatabase(config.dbPath);
  const registry = new AgentRegistry();
  const queue = new JobQueue(db, { registry, concurrency: config.concurrency, timeoutMs: config.jobTimeoutMs });
  const server = createBridgeServer({ config, db, registry, queue, certificateFingerprint: fingerprint });
  server.listen(config.port, config.host, () => {
    const host = publicHost();
    console.log(`Memora Bridge ${BRIDGE_VERSION}`);
    console.log(`  URL        ${config.noTls ? "http" : "https"}://${host}:${config.port}`);
    if (fingerprint) console.log(`  SHA-256    ${fingerprint}`);
    console.log(`  Database   ${config.dbPath}`);
    console.log("  Pair from Memora › 設定 › 外部AIエージェント › Memora Bridge.");
    console.log(config.noTls ? "  WARNING: TLS disabled; use for local tests only." : "  TLS enabled. The iPhone pins this certificate fingerprint.");
  });
  queue.start();
  const shutdown = () => {
    queue.stop();
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 2_000).unref();
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
} else if (command === "pair") {
  if (!config.noTls) ensureCertificate(config);
  const fingerprint = config.noTls ? null : certificateFingerprint(config.certPath);
  const db = openDatabase(config.dbPath);
  const workspace = argument("--workspace") || "personal";
  const pairing = startPairing(db, { deviceName: "Memora", workspaceId: workspace });
  const url = `${config.noTls ? "http" : "https"}://${publicHost()}:${config.port}/?code=${pairing.code}`;
  console.log(`One-time pairing code: ${pairing.code}`);
  console.log(`Expires: ${pairing.expiresAt}`);
  console.log(`URL: ${url}`);
  if (fingerprint) console.log(`Certificate SHA-256: ${fingerprint}`);
  console.log("Enter the code and certificate fingerprint in Memora. Do not share this code.");
  qrcode.generate(JSON.stringify({ url, code: pairing.code, fingerprint }), { small: true });
  process.exit(0);
} else if (command === "mcp-token") {
  const db = openDatabase(config.dbPath);
  const workspace = argument("--workspace") || "personal";
  const name = argument("--name") || "mcp";
  const days = Number(argument("--expires-days") || 30);
  const token = createMCPToken(db, workspace, name, days);
  console.log(`Workspace: ${workspace}`);
  console.log(`Expires: ${token.expiresAt}`);
  console.log(`MCP token: ${token.token}`);
  console.log("Store it in the MCP client's environment as MEMORA_MCP_TOKEN. It is shown once.");
  console.log(`Example: MEMORA_MCP_TOKEN=${token.token} node ${new URL(import.meta.url).pathname} mcp`);
  process.exit(0);
} else if (command === "mcp") {
  const db = openDatabase(config.dbPath);
  const token = process.env.MEMORA_MCP_TOKEN || argument("--token");
  const workspace = mcpTokenIsValid(db, token);
  if (!workspace) {
    console.error("MEMORA_MCP_TOKEN is missing, invalid or revoked.");
    console.error("Create one with: node src/main.js mcp-token --workspace personal --name codex");
    process.exit(2);
  }
  runMCP({ db, workspaceId: workspace }).catch(error => {
    console.error("MCP server failed:", error?.message || error);
    process.exit(1);
  });
} else if (command === "capabilities") {
  const registry = new AgentRegistry();
  registry.capabilities().then(capabilities => {
    console.log(JSON.stringify({ version: BRIDGE_VERSION, agents: capabilities }, null, 2));
  }).catch(error => {
    console.error(error?.message || error);
    process.exit(1);
  });
} else {
  console.error("Usage: node src/main.js [serve|pair|mcp-token|mcp|capabilities|version]");
  process.exit(2);
}

function argument(name) {
  const index = process.argv.indexOf(name);
  return index >= 0 ? process.argv[index + 1] : null;
}

function publicHost() {
  if (config.publicHost) return config.publicHost;
  for (const values of Object.values(os.networkInterfaces())) {
    for (const value of values || []) {
      if (value.family === "IPv4" && !value.internal) return value.address;
    }
  }
  return "127.0.0.1";
}
