#!/usr/bin/env node
import os from "node:os";
import process from "node:process";
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import qrcode from "qrcode-terminal";
import { bridgeConfig, BRIDGE_VERSION } from "./config.js";
import { openDatabase } from "./db.js";
import { AgentRegistry } from "./agents/registry.js";
import { JobQueue } from "./jobs.js";
import { createBridgeServer } from "./server.js";
import { ensureCertificate, certificateFingerprint } from "./security/tls.js";
import { createMCPToken, mcpTokenIsValid, startPairing } from "./pairing.js";
import { runMCP } from "./mcp/server.js";
import { readClaudeKey, removeClaudeKey, saveClaudeKey, verifyClaudeKey } from "./claudeKey.js";

// The Bridge state contains a device token hash, MCP token hashes and mirrored
// content. Keep every file it creates private to this OS user.
process.umask(0o077);
const command = process.argv[2] || "serve";
const config = bridgeConfig();
const AUTOSTART_LABEL = "app.memora.bridge";

if (command === "version" || command === "--version") {
  console.log(BRIDGE_VERSION);
  process.exit(0);
}

if (command === "serve" || command === "setup") {
  if (!config.noTls) ensureCertificate(config);
  const fingerprint = config.noTls ? null : certificateFingerprint(config.certPath);
  const db = openDatabase(config.dbPath);
  const registry = new AgentRegistry(config);
  const queue = new JobQueue(db, { registry, concurrency: config.concurrency, timeoutMs: config.jobTimeoutMs });
  const server = createBridgeServer({ config, db, registry, queue, certificateFingerprint: fingerprint });
  let pairingTimer = null;
  server.listen(config.port, config.host, () => {
    const host = publicHost();
    console.log(`Memora Bridge ${BRIDGE_VERSION}${command === "setup" ? " · セットアップ" : ""}`);
    console.log(`  URL        ${config.noTls ? "http" : "https"}://${host}:${config.port}`);
    if (fingerprint) console.log(`  SHA-256    ${fingerprint}`);
    console.log(`  Database   ${config.dbPath}`);
    console.log("  Pair from Memora › 設定 › 使うAI › Memora Bridge（QRコードを読み取る）.");
    console.log(config.noTls ? "  WARNING: TLS disabled; use for local tests only." : "  TLS enabled. The iPhone pins this certificate fingerprint.");
    // Only an interactive terminal gets a pairing code and QR. Launchd and
    // redirected logs never receive (or retain) a code; use `pair` explicitly.
    if (process.stdout.isTTY && process.stdin.isTTY) {
      printPairingQR(db, config, fingerprint);
      // Rotate locally in the terminal before the five-minute code expires. The
      // pairing QR and code are never exposed through an HTTP endpoint.
      pairingTimer = setInterval(() => printPairingQR(db, config, fingerprint), 4 * 60_000);
      pairingTimer.unref?.();
    } else {
      console.log("  ペアリングするには、ターミナルで `node src/main.js pair` を実行してコードとQRを発行してください。");
    }
  });
  queue.start();
  const shutdown = () => {
    if (pairingTimer) clearInterval(pairingTimer);
    queue.stop();
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 2_000).unref();
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
} else if (command === "autostart") {
  const action = process.argv[3] || "status";
  if (action === "install") installAutostart();
  else if (action === "uninstall") uninstallAutostart();
  else if (action === "status") autostartStatus();
  else {
    console.error("Usage: node src/main.js autostart [install|uninstall|status]");
    process.exit(2);
  }
} else if (command === "claude-key") {
  const action = process.argv[3] || "verify";
  if (action === "set") {
    try {
      await saveClaudeKey();
      console.log("Claude CodeのAPIキーをMacのKeychainに保存しました。値は表示しません。");
      console.log("このキーはAPI課金に使われ、Claudeサブスクリプションのログインには使いません。");
    } catch (error) {
      console.error(error.message || "APIキーを保存できませんでした。");
      process.exit(1);
    }
  } else if (action === "verify") {
    const configured = verifyClaudeKey();
    console.log(configured ? "Claude CodeのAPIキーはKeychainに保存されています。" : "Claude CodeのAPIキーがKeychainにありません。");
    process.exit(configured ? 0 : 1);
  } else if (action === "remove") {
    const removed = removeClaudeKey();
    console.log(removed ? "Claude CodeのAPIキーをKeychainから削除しました。" : "削除するAPIキーが見つかりませんでした。");
  } else {
    console.error("Usage: node src/main.js claude-key [set|verify|remove]");
    process.exit(2);
  }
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
  const registry = new AgentRegistry(config);
  registry.capabilities().then(capabilities => {
    console.log(JSON.stringify({ version: BRIDGE_VERSION, agents: capabilities }, null, 2));
  }).catch(error => {
    console.error(error?.message || error);
    process.exit(1);
  });
} else {
  console.error("Usage: node src/main.js [setup|serve|pair|autostart|claude-key|mcp-token|mcp|capabilities|version]");
  process.exit(2);
}

function argument(name) {
  const index = process.argv.indexOf(name);
  return index >= 0 ? process.argv[index + 1] : null;
}

function printPairingQR(db, config, fingerprint) {
  try {
    const pairing = startPairing(db, { deviceName: "Memora", workspaceId: "personal" });
    const url = `${config.noTls ? "http" : "https"}://${publicHost()}:${config.port}/?code=${pairing.code}`;
    console.log("");
    console.log(`ペアリングコード（5分有効・1回限り）: ${pairing.code}`);
    console.log(`期限: ${pairing.expiresAt}`);
    console.log(`QRをiPhoneの「Memora Bridge」→「QRコードを読み取る」で読み取ります。`);
    if (fingerprint) console.log(`証明書 SHA-256: ${fingerprint}`);
    qrcode.generate(JSON.stringify({ url, code: pairing.code, fingerprint }), { small: true });
  } catch (error) {
    console.error("QRコードを表示できませんでした:", error?.message || error);
  }
}

function autostartPlistPath() {
  return path.join(os.homedir(), "Library", "LaunchAgents", `${AUTOSTART_LABEL}.plist`);
}

function xmlEscape(value) {
  return String(value).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function installAutostart() {
  if (process.platform !== "darwin") {
    console.error("ログイン時の自動起動はmacOSでのみ利用できます。");
    process.exit(1);
  }
  const plist = autostartPlistPath();
  const logDir = path.join(os.homedir(), "Library", "Logs");
  const mainPath = fileURLToPath(import.meta.url);
  const args = [process.execPath, mainPath, "serve"].map(value => `    <string>${xmlEscape(value)}</string>`).join("\n");
  const launchPath = process.env.PATH || "/usr/bin:/bin:/usr/sbin:/sbin";
  const contents = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>${AUTOSTART_LABEL}</string>
  <key>ProgramArguments</key><array>
${args}
  </array>
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string>${xmlEscape(launchPath)}</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>${xmlEscape(path.join(logDir, "MemoraBridge.log"))}</string>
  <key>StandardErrorPath</key><string>${xmlEscape(path.join(logDir, "MemoraBridge.err.log"))}</string>
</dict></plist>
`;
  fs.mkdirSync(path.dirname(plist), { recursive: true });
  fs.mkdirSync(logDir, { recursive: true });
  fs.writeFileSync(plist, contents, { mode: 0o600 });
  const uid = typeof process.getuid === "function" ? process.getuid() : "";
  spawnSync("launchctl", ["bootout", `gui/${uid}`, plist], { stdio: "ignore" });
  const loaded = spawnSync("launchctl", ["bootstrap", `gui/${uid}`, plist], { encoding: "utf8" });
  if (loaded.status !== 0) {
    console.error("自動起動の登録に失敗しました:", (loaded.stderr || "unknown").trim());
    process.exit(1);
  }
  console.log("ログイン時にMemora Bridgeを自動起動するよう登録しました。");
  console.log("解除: node src/main.js autostart uninstall");
}

function uninstallAutostart() {
  const plist = autostartPlistPath();
  const uid = typeof process.getuid === "function" ? process.getuid() : "";
  spawnSync("launchctl", ["bootout", `gui/${uid}`, plist], { stdio: "ignore" });
  try { fs.unlinkSync(plist); } catch {}
  console.log("Memora Bridgeの自動起動を解除しました。");
}

function autostartStatus() {
  const plist = autostartPlistPath();
  const exists = fs.existsSync(plist);
  const uid = typeof process.getuid === "function" ? process.getuid() : "";
  const result = spawnSync("launchctl", ["print", `gui/${uid}/${AUTOSTART_LABEL}`], { stdio: "ignore" });
  console.log(exists ? `自動起動の設定ファイル: ${plist}` : "自動起動は設定されていません。");
  console.log(result.status === 0 ? "現在読み込まれています。" : "現在は読み込まれていません。");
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
