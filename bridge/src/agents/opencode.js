import { spawn } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import net from "node:net";
import path from "node:path";
import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, processSucceeded, runProcess, temporaryWorkspace, removeDirectory } from "../security/process.js";

export const MAX_PROMPT_BYTES = 96_000;
const FALLBACK_MODELS = ["opencode-go/deepseek-v4.1-flash"];
const API_MODEL_PATH = "/api/model";
const MODEL_LIMIT_TTL_MS = 24 * 60 * 60_000;
const MODEL_LIMIT_RETRY_MS = 30 * 60_000;
const MODEL_LIMIT_CACHE_FILE = "opencode-model-limits.json";

export class OpenCodeAgent extends BaseAgent {
  constructor({ cacheDir = null, now = () => Date.now() } = {}) {
    super({ id: "opencode", name: "OpenCode", command: "opencode" });
    const configuredDir = cacheDir || process.env.MEMORA_BRIDGE_DIR?.trim() || null;
    this.limitCacheDir = configuredDir ? path.resolve(configuredDir) : null;
    this.now = now;
    this.modelLimits = {};
    this.models = [];
    this.limitsRefreshPromise = null;
    this.limitCache = this.loadLimitCache();
    this.modelLimits = filterOpenCodeLimits(this.limitCache.limits, this.limitCache.models);
  }

  async check() {
    if (!executablePath("opencode")) return { available: false, reason: "not-installed", models: [] };
    const cwd = temporaryWorkspace();
    try {
      const plain = await runQuiet(["models"], cwd, { timeoutMs: 20_000 });
      let models = plain && processSucceeded(plain) ? parseOpenCodeModelList(plain.stdout) : [];

      // Newer OpenCode releases expose limits through `api GET /api/model`.
      // Older V1 output is an ID line followed by pretty-printed JSON, which
      // `parseOpenCodeModels` reads only when the plain list cannot name models.
      if (!models.length) {
        const verbose = await runQuiet(["models", "--verbose"], cwd, { timeoutMs: 20_000 });
        const parsed = verbose && processSucceeded(verbose)
          ? parseOpenCodeModels(verbose.stdout)
          : { models: [], limits: {} };
        if (parsed.models.length) {
          this.models = parsed.models;
          this.scheduleModelLimitRefresh(parsed.models);
          return { available: true, reason: null, models: parsed.models };
        }
        return plain && processSucceeded(plain)
          ? { available: false, reason: "no-opencode-models", models: [] }
          : { available: false, reason: "opencode-unavailable", models: [] };
      }

      this.models = models;
      // Limit retrieval can start a loopback server or query the running
      // OpenCode service. Never wait for that here: AI requests check health.
      this.scheduleModelLimitRefresh(models);
      return { available: true, reason: null, models };
    } finally {
      removeDirectory(cwd);
    }
  }

  scheduleModelLimitRefresh(models) {
    void this.refreshModelLimits({ force: false, models });
  }

  /// Fetches and persists model limits without blocking health checks or an
  /// in-flight AI request. Previous limits remain active until a refresh
  /// succeeds; only one refresh can run at a time.
  async refreshModelLimits({ force = true, models = null } = {}) {
    if (this.limitsRefreshPromise) return this.limitsRefreshPromise;
    const requested = models && models.length
      ? models
      : (this.models.length ? this.models : this.limitCache.models);
    const targetModels = normalizeModelIDs(requested);
    if (!targetModels.length) return false;
    if (!force && this.limitFailureActive()) return false;
    const task = this.performModelLimitRefresh(targetModels, force);
    this.limitsRefreshPromise = task;
    try {
      return await task;
    } finally {
      if (this.limitsRefreshPromise === task) this.limitsRefreshPromise = null;
    }
  }

  async performModelLimitRefresh(models, force) {
    const cwd = temporaryWorkspace();
    try {
      const version = await readOpenCodeVersion(cwd);
      if (!force && !this.shouldRefreshModelLimits(models, version)) return false;
      const api = await readApiLimits(cwd, models);
      let limits = api.ok ? filterOpenCodeLimits(api.limits, models) : {};
      if (!Object.keys(limits).length) {
        const verbose = await runQuiet(["models", "--verbose"], cwd, { timeoutMs: 20_000 });
        if (verbose && processSucceeded(verbose)) {
          const parsed = parseOpenCodeModels(verbose.stdout);
          limits = filterOpenCodeLimits(parsed.limits, models);
        }
      }
      if (!Object.keys(limits).length) return this.recordLimitFailure();
      this.limitCache = {
        opencodeVersion: version,
        models: normalizeModelIDs(models),
        limits,
        fetchedAt: this.now(),
        failedAt: 0
      };
      this.modelLimits = limits;
      this.saveLimitCache();
      return true;
    } catch {
      return this.recordLimitFailure();
    } finally {
      removeDirectory(cwd);
    }
  }

  shouldRefreshModelLimits(models, version) {
    const cache = this.limitCache;
    if (!cache.fetchedAt || !Object.keys(cache.limits).length) return true;
    if (this.now() - cache.fetchedAt >= MODEL_LIMIT_TTL_MS) return true;
    if (!sameModelList(cache.models, models)) return true;
    if (version !== null && cache.opencodeVersion !== version) return true;
    return false;
  }

  limitFailureActive() {
    return this.limitCache.failedAt > 0
      && this.now() - this.limitCache.failedAt < MODEL_LIMIT_RETRY_MS;
  }

  recordLimitFailure() {
    this.limitCache.failedAt = this.now();
    this.saveLimitCache();
    return false;
  }

  limitCachePath() {
    return this.limitCacheDir ? path.join(this.limitCacheDir, MODEL_LIMIT_CACHE_FILE) : null;
  }

  loadLimitCache() {
    const empty = { opencodeVersion: null, models: [], limits: {}, fetchedAt: 0, failedAt: 0 };
    const file = this.limitCachePath();
    if (!file) return empty;
    try {
      const parsed = JSON.parse(fs.readFileSync(file, "utf8"));
      if (!parsed || typeof parsed !== "object") return empty;
      const models = normalizeModelIDs(Array.isArray(parsed.models) ? parsed.models : []);
      const limits = filterOpenCodeLimits(parsed.limits, models);
      const fetchedAt = Number.isFinite(parsed.fetchedAt) && parsed.fetchedAt > 0 ? parsed.fetchedAt : 0;
      const failedAt = Number.isFinite(parsed.failedAt) && parsed.failedAt > 0 ? parsed.failedAt : 0;
      return {
        opencodeVersion: typeof parsed.opencodeVersion === "string" ? parsed.opencodeVersion : null,
        models,
        limits,
        fetchedAt,
        failedAt
      };
    } catch {
      return empty;
    }
  }

  saveLimitCache() {
    const file = this.limitCachePath();
    if (!file) return;
    try {
      fs.mkdirSync(this.limitCacheDir, { recursive: true, mode: 0o700 });
      const temporary = `${file}.${process.pid}.tmp`;
      fs.writeFileSync(temporary, JSON.stringify(this.limitCache), { mode: 0o600 });
      fs.renameSync(temporary, file);
    } catch {
      try { fs.rmSync(`${file}.${process.pid}.tmp`, { force: true }); } catch {}
    }
  }

  modelLimit(model) {
    const reported = this.modelLimits[model] || {};
    const context = Number.isFinite(reported.contextTokens) && reported.contextTokens > 0 ? reported.contextTokens : null;
    const output = Number.isFinite(reported.maxOutputTokens) && reported.maxOutputTokens > 0 ? reported.maxOutputTokens : null;
    const hasReported = context !== null || output !== null;
    return {
      contextTokens: context,
      maxOutputTokens: output,
      maxRequestBytes: MAX_PROMPT_BYTES,
      source: hasReported ? "opencode-cli" : "bridge-code",
      note: hasReported
        ? "OpenCode CLIが報告した上限です。プロンプトは96,000バイトまでです。"
        : "OpenCodeへ渡すプロンプトは96,000バイトまでです。コンテキストと出力の上限は未確認です。"
    };
  }

  async execute({ prompt, model, signal, timeoutMs, onPartial }) {
    const bytes = Buffer.byteLength(prompt, "utf8");
    if (bytes > MAX_PROMPT_BYTES) throw new Error("opencode-prompt-too-large");
    const cwd = temporaryWorkspace();
    const selected = model && model !== "opencode" ? model : FALLBACK_MODELS[0];
    // Deny every tool, not only edit/bash/webfetch. The prompt is supplied
    // inline and the answer is text; this worker never needs file, shell,
    // network, task, question, LSP or skill access.
    const config = JSON.stringify({
      permission: {
        "*": "deny",
        read: "deny",
        edit: "deny",
        glob: "deny",
        grep: "deny",
        list: "deny",
        bash: "deny",
        task: "deny",
        external_directory: "deny",
        todowrite: "deny",
        question: "deny",
        webfetch: "deny",
        websearch: "deny",
        lsp: "deny",
        doom_loop: "deny",
        skill: "deny"
      }
    });
    const env = childEnvironment({ OPENCODE_CONFIG_CONTENT: config });
    try {
      let partial = "";
      const result = await runProcess({
        command: "opencode",
        args: ["run", "--format", "json", "--standalone", "--model", selected, prompt],
        cwd, env, signal, timeoutMs,
        onStdoutLine: line => {
          if (!onPartial) return;
          try {
            const value = collectText(JSON.parse(line));
            if (value && value.length > partial.length && value.startsWith(partial)) {
              partial = value;
              onPartial(partial);
            }
          } catch {}
        }
      });
      this.requireSuccess(result, "opencode-exec");
      const text = extractOpenCodeText(result.stdout);
      return this.output(text);
    } finally {
      try { fs.rmSync(cwd, { recursive: true, force: true }); } catch {}
    }
  }
}

async function runQuiet(args, cwd, { env = childEnvironment(), timeoutMs = 10_000 } = {}) {
  try {
    return await runProcess({ command: "opencode", args, cwd, env, timeoutMs });
  } catch {
    return null;
  }
}

async function openCodeServiceState(cwd) {
  const result = await runQuiet(["service", "status"], cwd, { timeoutMs: 3_000 });
  if (!result || !processSucceeded(result)) return "unknown";
  const output = String(result.stdout || "").trim();
  if (/https?:\/\//.test(output)) return "running";
  if (/stopped|停止|未設定/i.test(output)) return "stopped";
  return "unknown";
}

async function runOpenCodeApi(cwd, extraArgs = [], { env = childEnvironment(), timeoutMs = 10_000 } = {}) {
  const result = await runQuiet(["api", ...extraArgs, "GET", API_MODEL_PATH], cwd, { env, timeoutMs });
  if (!result || !processSucceeded(result)) return { ok: false, limits: {} };
  const parsed = parseOpenCodeApiModels(result.stdout);
  // `ok` means the API answered with a data array; empty limits stay
  // unconfirmed instead of being guessed from a model name.
  if (parsed.valid) return { ok: true, limits: parsed.limits, models: parsed.models };
  return { ok: false, limits: {}, models: [] };
}

function normalizeModelIDs(models) {
  return [...new Set((Array.isArray(models) ? models : [])
    .filter(id => typeof id === "string")
    .map(id => id.trim())
    .filter(id => id && !/\s/.test(id)))].sort();
}

function sameModelList(left, right) {
  if (!Array.isArray(left) || !Array.isArray(right) || left.length !== right.length) return false;
  return left.every((id, index) => id === right[index]);
}

async function readOpenCodeVersion(cwd) {
  const result = await runQuiet(["--version"], cwd, { timeoutMs: 3_000 });
  if (!result || !processSucceeded(result)) return null;
  const line = String(result.stdout || result.stderr || "").trim().split(/\r?\n/)[0]?.trim() || "";
  return line ? line.slice(0, 200) : null;
}

async function readApiLimits(cwd, models) {
  const state = await openCodeServiceState(cwd);
  let direct = null;
  if (state !== "stopped") {
    direct = await runOpenCodeApi(cwd, [], { timeoutMs: 4_000 });
    if (direct.ok && Object.keys(direct.limits).length) return direct;
  }
  const temporary = await temporaryOpenCodeApiLimits(cwd, models);
  if (temporary.ok && Object.keys(temporary.limits).length) return temporary;
  if (direct?.ok) return direct;
  return temporary;
}

async function temporaryOpenCodeApiLimits(cwd, allowedModels) {
  const port = await reserveLoopbackPort();
  if (!port) return { ok: false, limits: {} };
  const password = crypto.randomBytes(32).toString("hex");
  const env = childEnvironment({ OPENCODE_SERVER_PASSWORD: password });
  let child;
  try {
    child = spawn("opencode", ["serve", "--hostname", "127.0.0.1", "--port", String(port)], {
      cwd, env, stdio: ["ignore", "pipe", "pipe"], detached: process.platform !== "win32"
    });
  } catch {
    return { ok: false, limits: {} };
  }
  let exited = false;
  child.once("exit", () => { exited = true; });
  child.once("error", () => { exited = true; });
  child.stdout?.resume?.();
  child.stderr?.resume?.();
  try {
    if (!await waitForLoopbackPort(port, 8_000, () => exited)) return { ok: false, limits: {} };
    // A fresh `serve` process starts answering before its model registry has
    // finished loading, so an immediate response can contain only some models.
    const allowed = new Set(allowedModels || []);
    const required = allowed.size;
    const deadline = Date.now() + 8_000;
    let last = { ok: false, limits: {}, models: [] };
    let lastPresent = -1;
    let stable = 0;
    while (Date.now() < deadline && !exited) {
      last = await runOpenCodeApi(cwd,
        ["--server", `http://127.0.0.1:${port}`], { env, timeoutMs: 10_000 });
      if (last.ok) {
        const present = last.models.filter(id => allowed.has(id)).length;
        if (present >= required) return last;
        if (Object.keys(last.limits).length && present === lastPresent) {
          stable++;
          if (stable >= 3) return last;
        } else {
          stable = 0;
        }
        lastPresent = present;
      }
      await new Promise(resolve => setTimeout(resolve, 300));
    }
    return last;
  } finally {
    await stopChildProcess(child);
  }
}

function reserveLoopbackPort() {
  return new Promise(resolve => {
    const server = net.createServer();
    server.once("error", () => resolve(null));
    server.listen(0, "127.0.0.1", () => {
      const address = server.address();
      const port = address && typeof address === "object" ? address.port : null;
      server.close(() => resolve(port));
    });
  });
}

function waitForLoopbackPort(port, timeoutMs, exited) {
  return new Promise(resolve => {
    const deadline = Date.now() + timeoutMs;
    const attempt = () => {
      if (exited() || Date.now() >= deadline) {
        resolve(false);
        return;
      }
      const socket = net.connect({ host: "127.0.0.1", port });
      let handled = false;
      const retry = () => {
        if (handled) return;
        handled = true;
        socket.destroy();
        setTimeout(attempt, 100);
      };
      socket.setTimeout(300);
      socket.once("connect", () => {
        if (handled) return;
        handled = true;
        socket.end();
        resolve(true);
      });
      socket.once("error", retry);
      socket.once("timeout", retry);
    };
    attempt();
  });
}

function stopChildProcess(child) {
  return new Promise(resolve => {
    if (!child || child.exitCode !== null || child.signalCode !== null) {
      resolve();
      return;
    }
    let settled = false;
    let killTimer = null;
    const finish = () => {
      if (settled) return;
      settled = true;
      if (killTimer) clearTimeout(killTimer);
      resolve();
    };
    child.once("exit", finish);
    child.once("close", finish);
    child.once("error", finish);
    const send = signal => {
      try {
        if (process.platform !== "win32" && child.pid) process.kill(-child.pid, signal);
        else child.kill(signal);
      } catch {}
    };
    send("SIGTERM");
    killTimer = setTimeout(() => {
      send("SIGKILL");
      setTimeout(finish, 250).unref?.();
    }, 2_000);
    killTimer.unref?.();
    if (child.exitCode !== null || child.signalCode !== null) finish();
  });
}

function positiveInteger(value) {
  const number = typeof value === "number" ? value : Number(value);
  return Number.isFinite(number) && number > 0 ? Math.trunc(number) : null;
}

function normalizeLimit(limit) {
  if (!limit || typeof limit !== "object") return null;
  let context = positiveInteger(limit.context ?? limit.contextTokens);
  const input = positiveInteger(limit.input);
  const output = positiveInteger(limit.output ?? limit.maxOutputTokens);
  if (context !== null && input !== null) context = Math.min(context, input);
  const result = {};
  if (context !== null) result.contextTokens = context;
  if (output !== null) result.maxOutputTokens = output;
  return Object.keys(result).length ? result : null;
}

function mergeLimit(limits, model, limit) {
  const normalized = normalizeLimit(limit);
  if (!normalized) return;
  limits[model] = { ...(limits[model] || {}), ...normalized };
}

function filterOpenCodeLimits(limits, models) {
  const allowed = new Set(models);
  const result = {};
  for (const [model, limit] of Object.entries(limits || {})) {
    if (!allowed.has(model)) continue;
    const normalized = normalizeLimit(limit);
    if (normalized) result[model] = normalized;
  }
  return result;
}

export function parseOpenCodeModelList(stdout) {
  // Keep every model the CLI reports; the iPhone provides search and
  // frequent-model ordering instead of silently dropping after 40 rows.
  return [...new Set(String(stdout || "").split(/\r?\n/)
    .map(line => line.trim())
    .filter(line => line && !/\s/.test(line) && line.includes("/")))];
}

/// Parses the V2 `opencode api GET /api/model` payload. Only real positive
/// numbers become limits; `limit.input` narrows the usable context when present.
export function parseOpenCodeApiModels(stdout) {
  const value = tryJSON(String(stdout || "").trim());
  if (!value || typeof value !== "object" || !Array.isArray(value.data)) {
    return { valid: false, limits: {} };
  }
  const limits = {};
  const models = [];
  const seen = new Set();
  for (const entry of value.data) {
    if (!entry || typeof entry !== "object" || entry.enabled === false) continue;
    const provider = typeof entry.providerID === "string" ? entry.providerID.trim() : "";
    const rawID = typeof entry.id === "string" ? entry.id.trim()
      : (typeof entry.modelID === "string" ? entry.modelID.trim() : "");
    if (!provider || !rawID || /\s/.test(provider) || /\s/.test(rawID)) continue;
    const model = rawID.includes("/") ? rawID : `${provider}/${rawID}`;
    if (!seen.has(model)) { seen.add(model); models.push(model); }
    mergeLimit(limits, model, entry.limit);
  }
  return { valid: true, limits, models };
}

/// Parses either a plain `opencode models` list or verbose JSON/JSONL records,
/// including V1's `provider/model` line followed by pretty-printed JSON. Unknown
/// shapes fall back to the plain list with no limits instead of inventing values.
export function parseOpenCodeModels(stdout) {
  const raw = String(stdout || "");
  const models = [];
  const limits = {};
  const seen = new Set();
  function addModel(id, limit) {
    if (typeof id !== "string" || !id.includes("/") || /\s/.test(id)) return;
    if (!seen.has(id)) { seen.add(id); models.push(id); }
    mergeLimit(limits, id, limit);
  }
  function recordID(value) {
    if (typeof value.providerID === "string" && typeof value.id === "string"
        && value.providerID.trim() && value.id.trim()) {
      return value.id.includes("/") ? value.id : `${value.providerID}/${value.id}`;
    }
    const id = value.id ?? value.model ?? value.name;
    return typeof id === "string" ? id : null;
  }
  function visit(value, depth = 0) {
    if (depth > 8 || value == null) return;
    if (Array.isArray(value)) { for (const item of value) visit(item, depth + 1); return; }
    if (typeof value !== "object") return;
    const id = recordID(value);
    if (id) addModel(id, value.limit ?? value.limits);
    if (Array.isArray(value.models)) visit(value.models, depth + 1);
    for (const [key, child] of Object.entries(value)) {
      if (key === "models" && Array.isArray(child)) continue;
      if (child && typeof child === "object") visit(child, depth + 1);
    }
  }
  function processJSON(parsed, associatedID = null) {
    visit(parsed);
    if (associatedID && parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
      const limit = parsed.limit ?? parsed.limits;
      if (limit && typeof limit === "object") addModel(associatedID, limit);
    }
  }
  const whole = tryJSON(raw);
  if (whole) processJSON(whole);
  let pendingModel = null;
  let buffer = null;
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    if (buffer !== null) {
      buffer += "\n" + trimmed;
      const parsed = tryJSON(buffer);
      if (parsed) {
        processJSON(parsed, pendingModel);
        buffer = null;
        pendingModel = null;
      } else if (buffer.length > 2_000_000) {
        buffer = null;
      }
      continue;
    }
    if (trimmed.startsWith("{") || trimmed.startsWith("[")) {
      const parsed = tryJSON(trimmed);
      if (parsed) {
        processJSON(parsed, pendingModel);
        pendingModel = null;
      } else {
        buffer = trimmed;
      }
      continue;
    }
    if (!/\s/.test(trimmed) && trimmed.includes("/") && !/[{}\[\],"]/.test(trimmed)) {
      addModel(trimmed, null);
      pendingModel = trimmed;
    }
  }
  return { models, limits };
}

export function extractOpenCodeText(stdout) {
  const raw = String(stdout || "");
  const whole = tryJSON(raw);
  if (whole) {
    const value = collectText(whole);
    if (value) return value;
  }
  const parts = [];
  for (const line of raw.split("\n")) {
    const parsed = tryJSON(line.trim());
    if (!parsed) continue;
    const value = collectText(parsed);
    if (value) parts.push(value);
  }
  return parts.join("").trim() || stripAnsi(raw).trim();
}

function tryJSON(value) {
  try { return JSON.parse(value); } catch { return null; }
}

function collectText(value, depth = 0) {
  if (depth > 8 || value == null) return "";
  if (typeof value === "string") return "";
  if (Array.isArray(value)) return value.map(item => collectText(item, depth + 1)).join("");
  if (typeof value !== "object") return "";
  if (value.type === "text" && typeof value.text === "string") return value.text;
  if (value.part?.type === "text" && typeof value.part.text === "string") return value.part.text;
  if (Array.isArray(value.parts)) return value.parts.map(item => collectText(item, depth + 1)).join("");
  if (value.message && typeof value.message === "object") return collectText(value.message, depth + 1);
  if (value.content) return collectText(value.content, depth + 1);
  if (value.result && typeof value.result === "string") return value.result;
  return "";
}

function stripAnsi(value) {
  return String(value).replace(/\u001b\[[0-9;]*m/g, "");
}
