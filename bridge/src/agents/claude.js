import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, runProcess, temporaryWorkspace } from "../security/process.js";

const MODELS = ["claude-fable-5-1", "claude-opus-5", "claude-sonnet-5", "claude-haiku-4-5"];

export class ClaudeCodeAgent extends BaseAgent {
  constructor() {
    super({ id: "claude-code", name: "Claude Code", command: "claude" });
  }

  apiKey() {
    return process.env.ANTHROPIC_API_KEY?.trim() || "";
  }

  async check() {
    if (!executablePath("claude")) return { available: false, reason: "not-installed", models: [] };
    // A Claude subscription OAuth token must not be reused by a third-party app.
    // --bare refuses OAuth/keychain auth, so an explicit API key is required.
    if (!this.apiKey()) {
      return {
        available: false,
        reason: "anthropic-api-key-required-subscription-oauth-not-allowed",
        models: MODELS
      };
    }
    return { available: true, reason: null, models: MODELS };
  }

  async execute({ prompt, model, schema, signal, timeoutMs }) {
    const cwd = temporaryWorkspace();
    const env = childEnvironment({ ANTHROPIC_API_KEY: this.apiKey() });
    const args = [
      "-p", "--bare", "--tools", "", "--disable-slash-commands",
      "--no-session-persistence", "--output-format", "json"
    ];
    if (model && model !== "claude-code") args.push("--model", model);
    if (schema) args.push("--json-schema", JSON.stringify(schema));
    const result = await runProcess({
      command: "claude", args, input: prompt, cwd, env, signal, timeoutMs
    });
    this.requireSuccess(result, "claude-exec");
    let parsed;
    try { parsed = JSON.parse(result.stdout.trim()); } catch {
      return this.output(result.stdout);
    }
    if (parsed?.is_error) throw new Error("claude-error");
    return this.output(parsed?.result ?? parsed?.content ?? result.stdout);
  }
}
