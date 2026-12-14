# Security and memory handoff

Date: 2026-12-14
Branch: `feat/security-memory-reliability`

## Start here

1. Read `SECURITY_MEMORY_FINDINGS.md`, then `SECURITY_MEMORY_PROGRESS.md`.
2. Read `bridge/README.md` and `docs/EXTERNAL_AI_BRIDGE.md`.
3. Run `cd bridge && npm test`, then
   `bash tools/checks/run-next-generation-checks.sh`.
4. Load `memora-design-review` before touching a screen.

## Current state

- The unauthenticated pairing start route is gone; codes are CLI-only.
- Pairing completion is rate-limited per client and globally.
- Sharing off has an authenticated disable route, a pending state and a retry.
- Mirror reads are gated by sharing state and expiry.
- Snapshot scope separates summaries, notes, transcripts, knowledge, tasks,
  documents and people.
- MCP knowledge kinds and decision history are partially corrected.
- Paged sync, agent cancellation and iOS job polling are still pending.

## Do not

- Re-add a network pairing-start endpoint without an authenticated admin design.
- Claim physical erasure of SQLite/WAL/backups; only logical revocation is
  implemented.
- Raise the 500-item cap without paging and atomic commit.
- Put codes/tokens in logs or docs.
- Merge to main while a P0 is open.

## Blocked / external

- Real Bridge on a second Mac.
- Apple sign-in provisioning, Google/e-mail OAuth, Claude API key.
- QR camera, VoiceOver, physical device.
