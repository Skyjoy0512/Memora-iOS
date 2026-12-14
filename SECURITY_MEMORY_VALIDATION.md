# Security and memory validation

Date: 2026-12-14
Baseline: `9232498f`

## Baseline

| Check | Result |
|---|---|
| Debug | Passed, 13 warnings |
| Release | Passed, 13 warnings |
| Full regression | Passed, exit 0, 342 PASS lines |
| Bridge Node tests | 5/5 baseline; 13/13 after changes |

## P0 evidence

| Check | Result | Evidence |
|---|---|---|
| HTTP pairing start refused | Verified | Node test; status 401 |
| CLI-issued code completes | Verified | Node test |
| Code reuse refused | Verified | Node test |
| Expired code refused | Verified | Node test |
| Pairing attempts bounded | Verified | Node test; 429 |
| Invalid workspace refused | Verified | Node test |
| Revoked device refused | Verified | Node test; 401 |
| Sharing disable revokes access | Verified | Node policy test |
| Stale policy cannot re-enable | Verified | Node policy test |
| Expired mirror unreadable | Verified | Node policy test |
| MCP token expiry | Verified | Node test |
| Agent timeout kills ignoring child | Verified | Node test; SIGKILL after SIGTERM |
| Split UTF-8 output | Verified | Node test |
| Agent adapter restrictions | Verified | Static contract test (OpenCode all-deny, Claude bare/API key, Codex read-only) |
| Paged final keep set | Verified | Node test; no deletion before final batch |
| Bridge file permissions | Implemented | Source review; no filesystem-mode test yet |
| iOS build | Passed | `bitrig build` |
| Runtime snapshot allowlist | Not Run | Source-contract test planned |
| MCP tool runtime contract | Not Run | Node tool-level test pending |
| Full regression after changes | Not Run | Pending |

## Not verified

- Physical device, Apple sign-in, QR camera.
- Real Bridge on a second Mac.
- Paged 500+ sync (not implemented).
- Agent cancellation/timeout (not implemented).
- VoiceOver and Reduce Motion.
