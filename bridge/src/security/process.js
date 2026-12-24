import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { StringDecoder } from "node:string_decoder";
import { redact } from "../crypto.js";

export const MAX_AGENT_OUTPUT = 4 * 1024 * 1024;

export function childEnvironment(extra = {}) {
  const names = ["PATH", "HOME", "USER", "LOGNAME", "LANG", "LC_ALL", "TERM", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "CODEX_HOME", "SHELL"];
  const env = {};
  for (const name of names) {
    if (process.env[name]) env[name] = process.env[name];
  }
  env.NO_COLOR = "1";
  env.MEMORA_BRIDGE_CHILD = "1";
  return { ...env, ...extra };
}

export function executablePath(command) {
  const pathValue = process.env.PATH || "";
  const extensions = process.platform === "win32" ? ["", ".exe", ".cmd", ".bat"] : [""];
  for (const dir of pathValue.split(path.delimiter)) {
    if (!dir) continue;
    for (const extension of extensions) {
      const candidate = path.join(dir, command + extension);
      try {
        fs.accessSync(candidate, fs.constants.X_OK);
        return candidate;
      } catch {}
    }
  }
  return null;
}

export function temporaryWorkspace() {
  return fs.mkdtempSync(path.join(os.tmpdir(), "memora-bridge-"));
}

export function removeDirectory(dir) {
  try { fs.rmSync(dir, { recursive: true, force: true, maxRetries: 2 }); } catch {}
}

/**
 * Run a fixed executable with a fixed argument array. Never use a shell, never
 * accept an executable or argument from the iOS request, and never inherit the
 * user's API keys except the adapter's explicit allowlist.
 */
export function runProcess({ command, args, input = "", cwd, env, timeoutMs, signal, maxOutput = MAX_AGENT_OUTPUT, onSpawn = null, onStdoutLine = null }) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd,
      env,
      shell: false,
      stdio: ["pipe", "pipe", "pipe"],
      detached: process.platform !== "win32"
    });
    let stdout = "";
    let stderr = "";
    let outputBytes = 0;
    let stderrBytes = 0;
    let stdoutLineBuffer = "";
    let settled = false;
    let timedOut = false;
    let killTimer = null;
    const stdoutDecoder = new StringDecoder("utf8");
    const stderrDecoder = new StringDecoder("utf8");

    const finish = (error, code, signalName) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      signal?.removeEventListener("abort", abort);
      stdout += stdoutDecoder.end();
      if (onStdoutLine && stdoutLineBuffer.trim()) {
        try { onStdoutLine(stdoutLineBuffer.trim()); } catch {}
        stdoutLineBuffer = "";
      }
      stderr += stderrDecoder.end();
      if (error) reject(error);
      else resolve({ stdout, stderr: redact(stderr).slice(0, 20_000), code, signal: signalName });
    };

    const kill = () => {
      if (child.exitCode !== null || child.signalCode !== null) return;
      try {
        if (process.platform !== "win32" && child.pid) process.kill(-child.pid, "SIGTERM");
        else child.kill("SIGTERM");
      } catch {}
      if (killTimer) return;
      killTimer = setTimeout(() => {
        killTimer = null;
        if (child.exitCode !== null || child.signalCode !== null) return;
        try {
          if (process.platform !== "win32" && child.pid) process.kill(-child.pid, "SIGKILL");
          else child.kill("SIGKILL");
        } catch {}
      }, 2_000);
      killTimer.unref?.();
    };

    const abort = () => {
      kill();
      finish(new Error("cancelled"));
    };

    const timer = setTimeout(() => {
      timedOut = true;
      kill();
      finish(new Error("timeout"));
    }, timeoutMs);

    signal?.addEventListener("abort", abort, { once: true });
    if (signal?.aborted) {
      abort();
      return;
    }

    if (onSpawn) onSpawn(child.pid);

    child.stdout.on("data", chunk => {
      const remaining = Math.max(0, maxOutput - outputBytes);
      const take = chunk.subarray(0, Math.min(chunk.length, remaining));
      outputBytes += take.length;
      const textChunk = stdoutDecoder.write(take);
      stdout += textChunk;
      if (onStdoutLine) {
        stdoutLineBuffer += textChunk;
        let newline;
        while ((newline = stdoutLineBuffer.indexOf("\n")) >= 0) {
          const line = stdoutLineBuffer.slice(0, newline).trim();
          stdoutLineBuffer = stdoutLineBuffer.slice(newline + 1);
          if (line) {
            try { onStdoutLine(line); } catch {}
          }
        }
      }
      if (chunk.length > take.length) {
        kill();
        finish(new Error("output-too-large"));
      }
    });
    child.stderr.on("data", chunk => {
      const remaining = Math.max(0, 20_000 - stderrBytes);
      const take = chunk.subarray(0, Math.min(chunk.length, remaining));
      stderrBytes += take.length;
      stderr += stderrDecoder.write(take);
    });
    child.on("error", error => finish(error));
    child.on("close", (code, signalName) => {
      if (killTimer) {
        clearTimeout(killTimer);
        killTimer = null;
      }
      if (timedOut) return;
      finish(null, code, signalName);
    });
    child.stdin.on("error", () => {});

    if (input) child.stdin.end(input, "utf8");
    else child.stdin.end();
  });
}

export function processSucceeded(result) {
  return result && result.code === 0;
}
