import { spawnSync } from "node:child_process";

// The API key is kept only in the macOS Keychain (never printed, written to
// config, or passed through logs). Reading falls back to the process
// environment for non-macOS hosts and automation.
export const CLAUDE_KEY_SERVICE = "app.memora.bridge.claude";
export const CLAUDE_KEY_ACCOUNT = "anthropic-api-key";

function keychain(args, options = {}) {
  return spawnSync("security", args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], ...options });
}

export function readClaudeKey() {
  if (process.platform === "darwin") {
    const result = keychain(["find-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE, "-w"]);
    if (result.status === 0 && result.stdout.trim()) return result.stdout.trim();
  }
  return String(process.env.ANTHROPIC_API_KEY || "").trim();
}

export function saveClaudeKey() {
  const key = String(process.env.ANTHROPIC_API_KEY || "").trim();
  if (!key) {
    throw new Error("ANTHROPIC_API_KEYを環境変数に入れてから実行してください。");
  }
  if (process.platform !== "darwin") {
    throw new Error("Keychainへの保存はmacOSでのみ利用できます。");
  }
  const result = keychain(["add-generic-password", "-U", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE, "-w", key]);
  if (result.status !== 0) throw new Error("KeychainへClaudeのAPIキーを保存できませんでした。");
}

export function verifyClaudeKey() {
  if (process.platform !== "darwin") return Boolean(readClaudeKey());
  const result = keychain(["find-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE, "-w"]);
  return result.status === 0 && Boolean(result.stdout.trim());
}

export function removeClaudeKey() {
  if (process.platform !== "darwin") return false;
  const result = keychain(["delete-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE]);
  return result.status === 0;
}
