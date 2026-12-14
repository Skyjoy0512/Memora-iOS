# Security and memory progress

Date: 2026-12-14
Branch: `feat/security-memory-reliability`

Status: Not Started / In Progress / Implemented / Verified / Blocked / Not Run

| Task | Status | Evidence |
|---|---|---|
| Phase 0 backup and branch | Verified | tag `backup/pre-security-memory-reliability`; branch from `9232498f` |
| Baseline Debug/Release | Verified | both passed, 13 warnings at `9232498f` |
| Baseline full regression | Verified | exit 0, 342 PASS lines at `9232498f` |
| Baseline Bridge tests | Verified | 5/5 before changes |
| Remove HTTP pairing start | Verified | Node test: 401 |
| Pairing attempt guard | Verified | Node test: 429 after failures |
| Workspace validation | Verified | Node test: invalid workspace refused |
| Sharing-off disable route | Verified | Node policy test; iOS offline UI screenshot |
| Pending removal retry | Implemented | iOS refresh retry; UI state |
| Sharing-off UI | Verified at 375 | `docs/native-polish/after/bridge-sharing-off-375.png` |
| Record body/summary/note scope | Implemented | source review; runtime snapshot test Not Run |
| Knowledge source subset | Implemented | source review; runtime snapshot test Not Run |
| MCP expiry enforcement | Verified | Node policy test |
| MCP token expiry | Verified | Node test |
| Bridge file permissions | Implemented | umask 0077; DB/WAL/SHM chmod 0600 |
| Build warnings | Verified | 13 → 11; two fixed, ten recorded |
| Privacy manifest | Verified | app + widget + share `.appex` contain `PrivacyInfo.xcprivacy` |
| Release readiness audit | In Progress | permissions/config/licenses reviewed; Always-location declaration needs review |
| OpenCode all-tool deny | Verified | Source contract test |
| Knowledge kind/history | Verified | in-memory MCP client test |
| Paged 500+ sync | Implemented | byte-aware batches; final `keepIDs`; Node paging test |
| Persistent sync cursor/session | Not Started | P1 |
| Agent cancellation/timeout | Verified | Node SIGTERM/SIGKILL and split UTF-8 tests |
| iOS job polling | Not Started | P1 |
| Native Documents/People | Not Started | P1 |
| Auth/release readiness | Not Started | P1 |

## Current test status

- Bridge Node tests: 14/14 passing after the P0/P1 changes.
- iOS Debug build: passed after the sharing UI/policy changes.
- Full regression: final run pending after the last sharing-copy edit.
- Runtime snapshot scope test: Not Run; a source contract test is planned.

## Next

1. Add the snapshot scope contract test and a runtime fixture if the model can be
   built cheaply.
2. Run the full runner, Debug/Release and preview.
3. Start paged synchronization.
