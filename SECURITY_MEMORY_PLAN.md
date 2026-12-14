# Security, memory reliability and native polish plan

Date: 2026-12-14
Review HEAD: `9232498f`
Branch: `feat/security-memory-reliability`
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

| Phase | Status |
|---|---|
| 0. Baseline and recovery | Verified |
| 1. Bridge security hardening | In Progress |
| 2. Memory synchronization | Not Started |
| 3. MCP and Knowledge | In Progress |
| 4. External AI reliability | Not Started |
| 5. Summary and writing quality | Not Started |
| 6. Native UI completion | In Progress |
| 7. Auth and release readiness | Not Started |
| 8. Meeting intelligence | Not Started |
| 9. Test infrastructure | In Progress |
| 10. Final validation | Not Started |

## Guardrails

- No unapproved Figma redesign.
- No destructive schema change without a migration and a test.
- No security claim stronger than the implementation.
- No code or token in logs or documentation.
- No full erasure claim for SQLite/WAL/backups; state logical revocation.
- Do not merge to main if a known P0 remains.
