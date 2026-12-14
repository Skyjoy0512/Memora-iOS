import crypto from "node:crypto";

export function randomToken(bytes = 32) {
  return crypto.randomBytes(bytes).toString("base64url");
}

export function randomPairingCode() {
  return String(crypto.randomInt(10_000_000, 99_999_999));
}

export function sha256(value) {
  return crypto.createHash("sha256").update(String(value)).digest("hex");
}

export function safeEqualHex(left, right) {
  if (typeof left !== "string" || typeof right !== "string") return false;
  const a = Buffer.from(left, "hex");
  const b = Buffer.from(right, "hex");
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

export function uuid() {
  return crypto.randomUUID();
}

export function redact(value) {
  if (value == null) return value;
  return String(value)
    .replace(/\b(sk-[A-Za-z0-9_-]{8,})\b/g, "[redacted-key]")
    .replace(/\b(Bearer\s+)[A-Za-z0-9._~+\/-]+=*/gi, "$1[redacted-token]")
    .replace(/\b[A-Za-z0-9_-]{40,}\b/g, "[redacted]");
}
