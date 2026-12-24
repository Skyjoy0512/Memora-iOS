import { childEnvironment, executablePath, processSucceeded, runProcess, temporaryWorkspace, removeDirectory } from "../security/process.js";
import { redact } from "../crypto.js";

export class AgentError extends Error {}

export class BaseAgent {
  constructor({ id, name, command }) {
    this.id = id;
    this.name = name;
    this.command = command;
    this.cachedHealth = null;
  }

  binary() {
    return executablePath(this.command);
  }

  async healthCheck() {
    if (this.cachedHealth && Date.now() - this.cachedHealth.at < 15_000) return this.cachedHealth.value;
    let value;
    if (!this.binary()) {
      value = { available: false, reason: "not-installed", models: [] };
    } else {
      try {
        value = await this.check();
      } catch (error) {
        value = { available: false, reason: redact(error?.message || "unavailable"), models: [] };
      }
    }
    this.cachedHealth = { at: Date.now(), value };
    return value;
  }

  async check() {
    return { available: true, reason: null, models: [] };
  }

  modelLimit() {
    return {
      contextTokens: null,
      maxOutputTokens: null,
      maxRequestBytes: null,
      source: "unverified",
      note: "上限が未確認です。"
    };
  }

  async execute() {
    throw new AgentError("not-implemented");
  }

  output(text) {
    const value = String(text || "").trim();
    if (!value) throw new AgentError("empty-output");
    return { text: value, usage: null };
  }

  async run(command, args, { input = "", cwd = temporaryWorkspace(), remove = true, env = childEnvironment(), signal, timeoutMs }) {
    try {
      return await runProcess({ command, args, input, cwd, env, signal, timeoutMs });
    } finally {
      if (remove) removeDirectory(cwd);
    }
  }

  requireSuccess(result, stage) {
    if (!processSucceeded(result)) {
      throw new AgentError(`${stage}:${redact(result?.stderr || "failed").slice(0, 240)}`);
    }
  }
}
