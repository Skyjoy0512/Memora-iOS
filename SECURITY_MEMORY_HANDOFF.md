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
  documents and people; document-only sharing works without a meeting.
- MCP knowledge kinds and decision history are corrected; an in-memory MCP client
  test covers decisions, open questions and history.
- Sync now stages batches in a server-side session and finalizes atomically;
  partial sessions are invisible and cannot delete existing data. A persistent
  client cursor is still pending.
- Agent timeout/cancel kills the child; iOS job polling remains pending.
- Privacy manifests are bundled for the app, Widget Extension and Share
  Extension.

## Repository

- Base: `9232498f`
- Backup tag: `backup/pre-security-memory-reliability` → `9232498f`
- Commits: `741cae47` security hardening, `fe91bfeb` persistence/tests,
  `0334e80e` native audit, `a656f787` warnings, `70bd46f5` privacy,
  `b90e593b` document-only sharing, `6a560425` atomic sync; the final
  docs/screenshots commit is HEAD.
- Full regression: 342 PASS / exit 0; Debug/Release 11 warnings; Bridge 15/15.
- Preview: log `2026-12-14T23-51-57-041428a5`.
- `main` was fast-forwarded from `9232498f` to `565b5fec` and pushed to
  `origin` and `github`. No conflict resolution or force-push was needed.
- The branch remains the development branch; `main` and the branch point at the
  same app tree.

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
