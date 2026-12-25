import { CodexAgent } from "./codex.js";
import { ClaudeCodeAgent } from "./claude.js";
import { OpenCodeAgent } from "./opencode.js";

export class AgentRegistry {
  constructor(config = {}) {
    this.config = config;
    this.agents = new Map();
    for (const agent of [new CodexAgent(config), new ClaudeCodeAgent(), new OpenCodeAgent({ cacheDir: config.dir || null })]) {
      this.agents.set(agent.id, agent);
    }
  }

  get(id) {
    return this.agents.get(id) || null;
  }

  all() {
    return [...this.agents.values()];
  }

  resolve(modelID) {
    const value = String(modelID || "").trim();
    const separator = value.indexOf(":");
    const engineID = separator > 0 ? value.slice(0, separator) : value;
    const agent = this.get(engineID);
    if (!agent) return null;
    return {
      agent,
      engineID,
      model: separator > 0 ? value.slice(separator + 1) : null
    };
  }

  async capabilities() {
    const maxConcurrency = Math.max(1, Number(this.config.concurrency || 1));
    const entries = await Promise.all(this.all().map(async agent => {
      const health = await agent.healthCheck();
      const modelLimits = {};
      for (const model of health.models || []) {
        const limit = typeof agent.modelLimit === "function" ? agent.modelLimit(model) : {};
        modelLimits[model] = {
          contextTokens: Number.isFinite(limit.contextTokens) ? limit.contextTokens : null,
          maxOutputTokens: Number.isFinite(limit.maxOutputTokens) ? limit.maxOutputTokens : null,
          maxRequestBytes: Number.isFinite(limit.maxRequestBytes) ? limit.maxRequestBytes : null,
          maxConcurrency,
          source: limit.source || "unverified",
          note: limit.note || "上限が未確認です。"
        };
      }
      return {
        id: agent.id,
        name: agent.name,
        available: health.available,
        reason: health.reason,
        models: health.models,
        modelLimits
      };
    }));
    return entries;
  }
}
