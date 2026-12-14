# Security, memory reliability and native polish plan

Date: 2026-12-14
Review HEAD: `9232498f`
Branch: `main` only (historical `feat/security-memory-reliability` was integrated; do not create new branches)
Backup: `backup/pre-security-memory-reliability` → `9232498f`

## Objective

Raise the existing Bridge, memory sharing, external-AI integration and native
screens to a release-ready standard. Reuse the current implementation; do not
add a second service, view or data model.

## Order

1. Bridge pairing authentication and brute-force resistance.
2. Sharing stop, revocation and deletion.
3. Explicit data allowlist and MCP access expiry.
4. Snapshot paging, revisions and resumable synchronization.
5. MCP knowledge/decision/history contract.
6. Agent cancellation, timeout and iOS job reconnect.
7. Writing quality and evaluation.
8. Documents, People, record and Bridge UI completion.
9. Auth/release readiness.
10. Meeting continuity.
11. Test infrastructure and permanent gates.

## Phase status

Current per-task status, evidence and remaining risks live in
`SECURITY_MEMORY_PROGRESS.md`; validation evidence is in
`SECURITY_MEMORY_VALIDATION.md`.

| Phase | Final status (2026-12-15) |
|---|---|
| 0. Baseline / Git workflow | Verified on main |
| 1. Bridge security hardening | Verified locally; live second-Mac reconnect Not Run |
| 2. Memory synchronization (atomic, persistent, delta) | Verified L3/L4; live app-restart Not Run |
| 3. MCP and Knowledge scope | Verified through production snapshots + MCP |
| 4. External AI jobs | Server Verified; iOS client Implemented, live polling Not Run |
| 5. Summary and writing quality | Offline Verified; real-model comparison Blocked |
| 6. Native UI maintenance | Verified for changed screen; VoiceOver/Reduce Motion Not Run |
| 7. Auth and release readiness | Local audit Verified; external auth Blocked |
| 8. Meeting intelligence / remaining continuity | Not Started (outside this pass) |
