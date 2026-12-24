import os from "node:os";
import path from "node:path";
import fs from "node:fs";

export const BRIDGE_VERSION = "0.1.0";
export const PROTOCOL_VERSION = 1;

export function bridgeDirectory() {
  const value = process.env.MEMORA_BRIDGE_DIR?.trim();
  const dir = value ? path.resolve(value) : path.join(os.homedir(), ".memora-bridge");
  fs.mkdirSync(dir, { recursive: true, mode: 0o700 });
  return dir;
}

function storedConfig(dir) {
  try {
    const raw = fs.readFileSync(path.join(dir, "config.json"), "utf8");
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch {
    return {};
  }
}

const REASONING_LEVELS = new Set(["low", "medium", "high", "xhigh"]);

export function bridgeConfig() {
  const dir = bridgeDirectory();
  const saved = storedConfig(dir);
  const savedCodex = saved.codex && typeof saved.codex === "object" ? saved.codex : {};
  const rawCodexModel = String(process.env.MEMORA_BRIDGE_CODEX_MODEL || savedCodex.model || "").trim();
  const codexModel = rawCodexModel && !rawCodexModel.startsWith("-") && /^[A-Za-z0-9._/@:-]+$/.test(rawCodexModel)
    ? rawCodexModel.slice(0, 200) : "";
  const rawReasoning = String(process.env.MEMORA_BRIDGE_CODEX_REASONING || savedCodex.reasoningEffort || "").trim().toLowerCase();
  return {
    dir,
    dbPath: path.join(dir, "bridge.sqlite"),
    certPath: path.join(dir, "bridge-cert.pem"),
    keyPath: path.join(dir, "bridge-key.pem"),
    host: process.env.MEMORA_BRIDGE_HOST?.trim() || "0.0.0.0",
    port: Number(process.env.MEMORA_BRIDGE_PORT || 8765),
    publicHost: process.env.MEMORA_BRIDGE_PUBLIC_HOST?.trim() || null,
    noTls: process.env.MEMORA_BRIDGE_NO_TLS === "1",
    jobTimeoutMs: Math.max(30_000, Number(process.env.MEMORA_BRIDGE_JOB_TIMEOUT_MS || 15 * 60_000)),
    maxBodyBytes: Math.max(64 * 1024, Number(process.env.MEMORA_BRIDGE_MAX_BODY || 2 * 1024 * 1024)),
    concurrency: Math.max(1, Math.min(4, Number(process.env.MEMORA_BRIDGE_CONCURRENCY || 1))),
    codexModel,
    codexReasoningEffort: REASONING_LEVELS.has(rawReasoning) ? rawReasoning : ""
  };
}

export function nowISO() {
  return new Date().toISOString();
}
