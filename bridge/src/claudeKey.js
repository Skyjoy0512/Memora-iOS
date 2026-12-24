import { spawnSync } from "node:child_process";

// The API key is kept only in the macOS Keychain (never printed, written to
// config, or passed through logs). Reading falls back to the process
// environment for non-macOS hosts and automation.
export const CLAUDE_KEY_SERVICE = "app.memora.bridge.claude";
export const CLAUDE_KEY_ACCOUNT = "anthropic-api-key";

function keychain(args, options = {}) {
  const settings = { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], ...options };
  if (settings.env === undefined) delete settings.env;
  return spawnSync("security", args, settings);
}

export function readClaudeKey() {
  if (process.platform === "darwin") {
    const result = keychain(["find-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE, "-w"]);
    if (result.status === 0 && result.stdout.trim()) return result.stdout.trim();
  }
  return String(process.env.ANTHROPIC_API_KEY || "").trim();
}

/// Reads a key without echoing it. Used only when stdin and stdout are a
/// terminal; automation uses ANTHROPIC_API_KEY instead.
export function promptHiddenKey({ input = process.stdin, output = process.stdout } = {}) {
  return new Promise((resolve, reject) => {
    if (!input.isTTY || !output.isTTY || typeof input.setRawMode !== "function") {
      reject(new Error("対話端末で実行するか、ANTHROPIC_API_KEYを環境変数に設定してください。"));
      return;
    }
    let value = "";
    let finished = false;
    const wasRaw = input.isRaw === true;
    output.write("ClaudeのAPIキーを入力してください（入力は表示されません）: ");
    input.setRawMode(true);
    input.resume();
    input.setEncoding?.("utf8");
    const cleanup = () => {
      input.removeListener("data", onData);
      try { input.setRawMode(wasRaw); } catch {}
      input.pause?.();
    };
    const finish = (error, key) => {
      if (finished) return;
      finished = true;
      cleanup();
      output.write("\n");
      if (error) reject(error);
      else resolve(key);
    };
    const onData = chunk => {
      const text = typeof chunk === "string" ? chunk : chunk.toString("utf8");
      for (const char of text) {
        if (char === "\u0003" || char === "\u0004") {
          finish(new Error("入力をキャンセルしました。"));
          return;
        }
        if (char === "\r" || char === "\n") {
          const key = value.trim();
          if (!key) finish(new Error("APIキーが空です。もう一度実行してください。"));
          else finish(null, key);
          return;
        }
        if (char === "\u007f" || char === "\b") {
          if (value.length > 0) value = value.slice(0, -1);
          continue;
        }
        if (char >= " ") value += char;
      }
    };
    input.on("data", onData);
  });
}

export async function readClaudeKeyForSave({ env = process.env, input = process.stdin, output = process.stdout } = {}) {
  const fromEnv = String(env.ANTHROPIC_API_KEY || "").trim();
  if (fromEnv) return fromEnv;
  if (input.isTTY && output.isTTY) return await promptHiddenKey({ input, output });
  throw new Error("ANTHROPIC_API_KEYが未設定です。対話端末で `node src/main.js claude-key set` を実行してキーを入力するか、ANTHROPIC_API_KEYを環境変数に設定してください。");
}

/// Stores the key through `security -i` with the command on stdin and the key
/// hex-encoded with -X, so the secret never appears in a process argument.
export async function saveClaudeKey(options = {}) {
  const platform = options.platform ?? process.platform;
  const key = options.key !== undefined
    ? String(options.key).trim()
    : await readClaudeKeyForSave(options);
  if (!key) throw new Error("ClaudeのAPIキーが空です。");
  if (platform !== "darwin") {
    throw new Error("Keychainへの保存はmacOSでのみ利用できます。");
  }
  const hex = Buffer.from(key, "utf8").toString("hex");
  const command = `add-generic-password -U -a ${CLAUDE_KEY_ACCOUNT} -s ${CLAUDE_KEY_SERVICE} -X ${hex}\n`;
  const env = options.env ?? process.env;
  const result = spawnSync("security", ["-i"], {
    encoding: "utf8", input: command, stdio: ["pipe", "pipe", "pipe"], env
  });
  if (result.status !== 0 || !verifyClaudeKey({ env })) {
    throw new Error("KeychainへClaudeのAPIキーを保存できませんでした。");
  }
}

export function verifyClaudeKey(options = {}) {
  if ((options.platform ?? process.platform) !== "darwin") return Boolean(readClaudeKey());
  const result = keychain(["find-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE, "-w"], options);
  return result.status === 0 && Boolean(result.stdout.trim());
}

export function removeClaudeKey(options = {}) {
  if ((options.platform ?? process.platform) !== "darwin") return false;
  const result = keychain(["delete-generic-password", "-a", CLAUDE_KEY_ACCOUNT, "-s", CLAUDE_KEY_SERVICE], options);
  return result.status === 0;
}
