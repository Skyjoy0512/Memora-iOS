import { CodexAgent } from "./codex.js";
import { ClaudeCodeAgent } from "./claude.js";
import { OpenCodeAgent } from "./opencode.js";

export class AgentRegistry {
  constructor() {
    this.agents = new Map();
    for (const agent of [new CodexAgent(), new ClaudeCodeAgent(), new OpenCodeAgent()]) {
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
    const entries = await Promise.all(this.all().map(async agent => {
      const health = await agent.healthCheck();
      return {
        id: agent.id,
        name: agent.name,
        available: health.available,
        reason: health.reason,
        models: health.models
      };
    }));
    return entries;
  }
}
