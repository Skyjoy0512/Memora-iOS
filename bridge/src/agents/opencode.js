import fs from "node:fs";
import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, processSucceeded, runProcess, temporaryWorkspace } from "../security/process.js";

export const MAX_PROMPT_BYTES = 96_000;
const FALLBACK_MODELS = ["opencode-go/deepseek-v4.1-flash"];

export class OpenCodeAgent extends BaseAgent {
  constructor() {
    super({ id: "opencode", name: "OpenCode", command: "opencode" });
    this.modelLimits = {};
  }

  async check() {
    if (!executablePath("opencode")) return { available: false, reason: "not-installed", models: [] };
    const cwd = temporaryWorkspace();
    this.modelLimits = {};
    try {
      // Newer OpenCode releases may expose per-model context/output through
      // `models --verbose`. The installed version is checked first; if the
      // flag or metadata is absent we fall back to the plain list and keep
      // limits null (never guessed).
      const verbose = await runProcess({
        command: "opencode", args: ["models", "--verbose"], cwd, env: childEnvironment(), timeoutMs: 20_000
      });
      if (processSucceeded(verbose)) {
        const parsed = parseOpenCodeModels(verbose.stdout);
        if (parsed.models.length) {
          this.modelLimits = parsed.limits;
          return { available: true, reason: null, models: parsed.models };
        }
      }
      const result = await runProcess({
        command: "opencode", args: ["models"], cwd, env: childEnvironment(), timeoutMs: 20_000
      });
      if (!processSucceeded(result)) {
        return { available: false, reason: "opencode-unavailable", models: [] };
      }
      // Keep every model the CLI reports; the iPhone provides search and
      // frequent-model ordering instead of silently dropping after 40 rows.
      const models = [...new Set(result.stdout.split("\n")
        .map(line => line.trim())
        .filter(line => line && !/\s/.test(line) && line.includes("/")))];
      if (!models.length) {
        return { available: false, reason: "no-opencode-models", models: [] };
      }
      return { available: true, reason: null, models };
    } finally {
      try { fs.rmSync(cwd, { recursive: true, force: true }); } catch {}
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

/// Parses either a plain `opencode models` list or verbose JSON/JSONL records
/// carrying a `limit: { context, output }` object. Unknown shapes fall back to
/// the plain list with no limits instead of inventing values.
export function parseOpenCodeModels(stdout) {
  const raw = String(stdout || "");
  const models = [];
  const limits = {};
  const seen = new Set();
  function addModel(id, limit) {
    if (typeof id !== "string" || !id.includes("/") || /\s/.test(id)) return;
    if (!seen.has(id)) { seen.add(id); models.push(id); }
    if (limit && typeof limit === "object") {
      const context = Number(limit.context ?? limit.contextTokens);
      const output = Number(limit.output ?? limit.maxOutputTokens);
      if (Number.isFinite(context) && context > 0) {
        limits[id] = { ...(limits[id] || {}), contextTokens: Math.trunc(context) };
      }
      if (Number.isFinite(output) && output > 0) {
        limits[id] = { ...(limits[id] || {}), maxOutputTokens: Math.trunc(output) };
      }
    }
  }
  function visit(value, depth = 0) {
    if (depth > 8 || value == null) return;
    if (Array.isArray(value)) { for (const item of value) visit(item, depth + 1); return; }
    if (typeof value !== "object") return;
    const id = value.id ?? value.model ?? value.name;
    if (typeof id === "string") addModel(id, value.limit ?? value.limits);
    if (Array.isArray(value.models)) visit(value.models, depth + 1);
    for (const [key, child] of Object.entries(value)) {
      if (key === "models" && Array.isArray(child)) continue;
      if (child && typeof child === "object") visit(child, depth + 1);
    }
  }
  const whole = tryJSON(raw);
  if (whole) visit(whole);
  for (const line of raw.split("\n")) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    const parsed = tryJSON(trimmed);
    if (parsed) { visit(parsed); continue; }
    if (!whole && !/\s/.test(trimmed) && trimmed.includes("/")) addModel(trimmed, null);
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
