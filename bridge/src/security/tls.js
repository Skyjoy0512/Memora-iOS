import fs from "node:fs";
import { spawnSync } from "node:child_process";

export function ensureCertificate({ certPath, keyPath }) {
  if (fs.existsSync(certPath) && fs.existsSync(keyPath)) return;
  const command = "openssl";
  const args = [
    "req", "-x509", "-newkey", "rsa:3072", "-nodes", "-sha256",
    "-keyout", keyPath, "-out", certPath, "-days", "825",
    "-subj", "/CN=Memora Bridge",
    "-addext", "subjectAltName=DNS:localhost,IP:127.0.0.1"
  ];
  const result = spawnSync(command, args, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  if (result.status !== 0) {
    throw new Error(`openssl failed: ${(result.stderr || result.error?.message || "unknown").slice(0, 300)}`);
  }
  fs.chmodSync(keyPath, 0o600);
}

export function certificateFingerprint(certPath) {
  const result = spawnSync("openssl", ["x509", "-in", certPath, "-noout", "-fingerprint", "-sha256"], {
    encoding: "utf8", stdio: ["ignore", "pipe", "pipe"]
  });
  if (result.status !== 0) throw new Error("Could not read certificate fingerprint");
  return result.stdout.trim().replace(/^.*=/, "").toUpperCase();
}
