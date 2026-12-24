import fs from "node:fs";
import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, processSucceeded, runProcess, temporaryWorkspace } from "../security/process.js";

export const MAX_PROMPT_BYTES = 96_000;
const FALLBACK_MODELS = ["opencode-go/deepseek-v4.1-flash"];

export class OpenCodeAgent extends BaseAgent {
  constructor() {
    super({ id: "opencode", name: "OpenCode", command: "opencode" });
  }

  async check() {
    if (!executablePath("opencode")) return { available: false, reason: "not-installed", models: [] };
    const cwd = temporaryWorkspace();
    try {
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

  modelLimit() {
    return {
      contextTokens: null,
      maxOutputTokens: null,
      maxRequestBytes: MAX_PROMPT_BYTES,
      source: "bridge-code",
      note: "OpenCodeへ渡すプロンプトは96,000バイトまでです。コンテキストと出力の上限は未確認です。"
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
