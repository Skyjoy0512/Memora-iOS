import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, runProcess, temporaryWorkspace } from "../security/process.js";
import { readClaudeKey } from "../claudeKey.js";

// CLI aliases only. The CLI resolves each alias to an actual model; the
// resolved model reported in its stream is recorded on the result usage.
const MODEL_ALIASES = ["fable", "opus", "sonnet", "haiku"];

export class ClaudeCodeAgent extends BaseAgent {
  constructor() {
    super({ id: "claude-code", name: "Claude Code", command: "claude" });
  }

  apiKey() {
    return readClaudeKey();
  }

  modelLimit() {
    return {
      contextTokens: null,
      maxOutputTokens: null,
      maxRequestBytes: null,
      source: "unverified",
      note: "Claude Codeの上限は未確認です。APIキー課金で、Claudeサブスクリプションのログインは使いません。"
    };
  }

  async check() {
    if (!executablePath("claude")) return { available: false, reason: "not-installed", models: [] };
    // A Claude subscription OAuth token must not be reused by a third-party app.
    // --bare refuses OAuth/keychain auth, so an explicit API key is required.
    if (!this.apiKey()) {
      return {
        available: false,
        reason: "anthropic-api-key-required-subscription-oauth-not-allowed",
        models: MODEL_ALIASES
      };
    }
    return { available: true, reason: null, models: MODEL_ALIASES };
  }

  async execute({ prompt, model, schema, signal, timeoutMs, onPartial }) {
    const cwd = temporaryWorkspace();
    const env = childEnvironment({ ANTHROPIC_API_KEY: this.apiKey() });
    const args = [
      "-p", "--bare", "--tools", "", "--disable-slash-commands",
      "--no-session-persistence", "--output-format", "stream-json",
      "--verbose", "--include-partial-messages"
    ];
    if (model && model !== "claude-code" && MODEL_ALIASES.includes(model)) args.push("--model", model);
    if (schema) args.push("--json-schema", JSON.stringify(schema));
    let partial = "";
    const result = await runProcess({
      command: "claude", args, input: prompt, cwd, env, signal, timeoutMs,
      onStdoutLine: line => {
        if (!onPartial) return;
        try {
          const event = JSON.parse(line);
          const delta = event?.event?.delta;
          if (delta?.type === "text_delta" && typeof delta.text === "string") {
            partial += delta.text;
            onPartial(partial);
          }
        } catch {}
      }
    });
    this.requireSuccess(result, "claude-exec");
    const parsed = parseClaudeStream(result.stdout);
    if (parsed.isError) throw new Error("claude-error");
    const text = parsed.text || result.stdout;
    const usage = parsed.usage || {};
    if (parsed.actualModel) usage.actualModel = parsed.actualModel;
    this.output(text);
    return { text: String(text).trim(), usage: Object.keys(usage).length ? usage : null };
  }
}

/// Parses Claude Code's stream-json output. Result events carry the final
/// answer; partial assistant text is collected only as a fallback. The actual
/// CLI-resolved model is recorded from init/result metadata, never guessed.
export function parseClaudeStream(stdout) {
  let text = "";
  let resultText = "";
  let partial = "";
  let actualModel = null;
  let isError = false;
  let usage = null;
  for (const line of String(stdout || "").split("\n")) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    let event;
    try { event = JSON.parse(trimmed); } catch { continue; }
    if (!event || typeof event !== "object") continue;
    if (event.type === "system" && event.subtype === "init" && typeof event.model === "string") {
      actualModel = event.model;
    }
    if (event.type === "assistant" && typeof event.message?.model === "string") {
      actualModel = event.message.model;
    }
    if (event.type === "stream_event") {
      const delta = event.event?.delta;
      if (delta?.type === "text_delta" && typeof delta.text === "string") partial += delta.text;
      continue;
    }
    if (event.type === "assistant") {
      const content = event.message?.content;
      if (Array.isArray(content)) {
        const joined = content.filter(block => block?.type === "text" && typeof block.text === "string")
          .map(block => block.text).join("");
        if (joined) partial = joined;
      }
    }
    if (event.type === "result") {
      if (typeof event.result === "string") resultText = event.result;
      if (event.is_error === true || event.subtype === "error") isError = true;
      if (typeof event.model === "string") actualModel = event.model;
      if (event.modelUsage && typeof event.modelUsage === "object") {
        const models = Object.keys(event.modelUsage);
        if (!actualModel && models.length === 1) actualModel = models[0];
      }
      if (event.usage && typeof event.usage === "object") usage = event.usage;
    }
  }
  return { text: resultText || partial, actualModel, isError, usage };
}
