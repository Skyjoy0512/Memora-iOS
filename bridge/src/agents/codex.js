import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { BaseAgent } from "./base.js";
import { childEnvironment, executablePath, processSucceeded, runProcess, temporaryWorkspace, removeDirectory } from "../security/process.js";

export class CodexAgent extends BaseAgent {
  constructor(config = {}) {
    super({ id: "codex", name: "Codex", command: "codex" });
    this.config = config;
  }

  modelLimit() {
    return {
      contextTokens: null,
      maxOutputTokens: null,
      maxRequestBytes: null,
      source: "unverified",
      note: "Codexの上限は未確認です。"
    };
  }

  async check() {
    const binary = executablePath("codex");
    const result = await runProcess({
      command: binary, args: ["login", "status"], cwd: temporaryWorkspace(),
      env: childEnvironment(), timeoutMs: 15_000
    });
    const output = `${result.stdout}\n${result.stderr}`.trim();
    if (result.code !== 0 || /not logged in|logged out|no credentials|please log in/i.test(output)) {
      return { available: false, reason: "codex-not-authenticated", models: [] };
    }
    return { available: true, reason: null, models: ["codex"] };
  }

  async execute({ prompt, model, schema, signal, timeoutMs }) {
    const root = temporaryWorkspace();
    const cwd = path.join(root, "work");
    const home = path.join(root, "home");
    fs.mkdirSync(cwd, { mode: 0o700 });
    fs.mkdirSync(home, { mode: 0o700 });
    // Use an empty CODEX_HOME so the person's config, skills, hooks and MCP
    // servers are not loaded. Only the CLI's auth file is linked; its contents
    // are never read by the bridge.
    const sourceHome = process.env.CODEX_HOME || path.join(os.homedir(), ".codex");
    const sourceAuth = path.join(sourceHome, "auth.json");
    if (fs.existsSync(sourceAuth)) {
      try { fs.symlinkSync(sourceAuth, path.join(home, "auth.json")); } catch {}
    }
    const outputPath = path.join(root, "last-message.txt");
    const schemaPath = schema ? path.join(root, "schema.json") : null;
    if (schemaPath) fs.writeFileSync(schemaPath, JSON.stringify(schema), { mode: 0o600 });
    const args = [
      "exec", "--skip-git-repo-check", "--sandbox", "read-only", "--ephemeral",
      "--ignore-user-config", "--ignore-rules", "--color", "never", "--json",
      "-C", cwd, "-o", outputPath
    ];
    // Only Bridge-side configuration can choose the Codex model or reasoning
    // depth. The iPhone merely selects the agent/model identifier; it cannot
    // inject CLI flags or arbitrary arguments.
    const configuredModel = this.config.codexModel || null;
    const selectedModel = configuredModel || (model && model !== "codex" ? model : null);
    if (selectedModel) args.push("-m", selectedModel);
    if (this.config.codexReasoningEffort) {
      args.push("-c", `model_reasoning_effort="${this.config.codexReasoningEffort}"`);
    }
    if (schemaPath) args.push("--output-schema", schemaPath);
    try {
      const result = await runProcess({
        command: "codex", args,
        input: prompt, cwd,
        env: childEnvironment({ CODEX_HOME: home }),
        signal, timeoutMs
      });
      this.requireSuccess(result, "codex-exec");
      const text = readCodexText(outputPath, result.stdout);
      const usage = readCodexUsage(result.stdout);
      this.output(text);
      return { text: String(text).trim(), usage };
    } finally {
      removeDirectory(root);
    }
  }
}

export function readCodexText(outputPath, stdout) {
  if (fs.existsSync(outputPath)) {
    const text = fs.readFileSync(outputPath, "utf8").trim();
    if (text) return text;
  }
  const messages = [];
  for (const line of String(stdout || "").split("\n")) {
    try {
      const event = JSON.parse(line);
      if (event.type === "item.completed" && event.item?.type === "agent_message" && event.item.text) {
        messages.push(event.item.text);
      }
      if (event.type === "error" && event.message) throw new Error(String(event.message).slice(0, 200));
    } catch (error) {
      if (error instanceof SyntaxError) continue;
      throw error;
    }
  }
  return messages.join("\n").trim();
}

function readCodexUsage(stdout) {
  for (const line of String(stdout || "").split("\n")) {
    try {
      const event = JSON.parse(line);
      if (event.type === "turn.completed" && event.usage) {
        return {
          inputTokens: event.usage.input_tokens ?? null,
          outputTokens: event.usage.output_tokens ?? null,
          cachedInputTokens: event.usage.cached_input_tokens ?? null
        };
      }
    } catch {}
  }
  return null;
}
