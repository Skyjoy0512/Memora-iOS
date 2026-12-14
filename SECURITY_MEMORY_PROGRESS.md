# Security and memory progress

Date: 2026-12-15
Branch: `main` (main-only development; no new branches)

Status: Not Started / In Progress / Implemented / Verified / Blocked / Not Run

| Task | Status | Evidence |
|---|---|---|
| Phase 0 backup and branch | Verified | tag `backup/pre-security-memory-reliability`; historical branch merged into main |
| GIT-1 Main-only workflow | Implemented | AGENTS.md Git rules; docs/scripts/supervisor audited; no new branch created |
| GIT-2 Existing branch audit | Implemented | all branches compared to main; askai branch superseded by main |
| Baseline Debug/Release | Verified | both passed, 13 warnings at `9232498f` |
| Baseline full regression | Verified | exit 0, 342 PASS lines at `9232498f` |
| Baseline Bridge tests | Verified | 5/5 before changes |
| Remove HTTP pairing start | Verified | Node test: 401 |
| Pairing attempt guard | Verified | Node test: 429 after failures |
| Workspace validation | Verified | Node test: invalid workspace refused |
| Sharing-off disable route | Verified | Node policy test; iOS offline UI screenshot |
| Pending removal retry | Implemented | iOS refresh retry; UI state |
| Document-only sharing | Implemented | no meeting required when another selected item exists |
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
| Paged 500+ sync | Verified | byte-aware batches; atomic sync session; Node incomplete/partial/commit test |
| Persistent client cursor | Not Started | P1; server sessions expire after 1h |
| Agent cancellation/timeout | Verified | Node SIGTERM/SIGKILL and split UTF-8 tests |
| iOS job polling | Not Started | P1 |
| Native Documents/People | Verified at 375 | `docs/native-polish/after/documents-375.png`, `people-375.png` |
| Auth/release readiness | In Progress | privacy manifest, usage strings, empty provider config reviewed; Always-location declaration Review Required |
| Main integration | Verified | `main` fast-forwarded `9232498f` → `565b5fec`, pushed to origin/github |

## Current test status

- Bridge Node tests: **15/15** passing after the P0/P1 changes.
- iOS Debug build: passed after the sharing UI/policy changes.
- Full regression: **342 PASS / exit 0**.
- Runtime snapshot scope test: Not Run; the source contract test passes.
- Privacy manifest: present in app and both `.appex` bundles.
- Build warnings: 13 → 11.

## Next

1. Run the final full runner, Release build and preview after the last edits.
2. Add a runtime snapshot fixture (document-only, source subset, notes off).
3. Implement a persistent sync session/cursor and iOS job polling.
4. Test Apple sign-in, Google/e-mail auth and a real Bridge on a device/second Mac.
