# Security and memory validation

Date: 2026-12-14
Baseline: `9232498f`

## Baseline

| Check | Result |
|---|---|
| Debug | Passed, 13 warnings |
| Release | Passed, 13 warnings |
| Full regression | Passed, exit 0, 342 PASS lines |
| Bridge Node tests | 5/5 baseline; 15/15 after changes |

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
| Sharing disable revokes access | Verified | Node policy test; iOS offline UI `docs/native-polish/after/bridge-sharing-off-375.png` |
| Stale policy cannot re-enable | Verified | Node policy test |
| Expired mirror unreadable | Verified | Node policy test |
| MCP token expiry | Verified | Node test |
| Agent timeout kills ignoring child | Verified | Node test; SIGKILL after SIGTERM |
| Split UTF-8 output | Verified | Node test |
| Agent adapter restrictions | Verified | Static contract test (OpenCode all-deny, Claude bare/API key, Codex read-only) |
| Paged final keep set | Verified | Node test; no deletion before final batch |
| Atomic staged sync | Verified | Node test: partial invisible, incomplete refused, disable cancels |
| Bridge file permissions | Implemented | Source review; no filesystem-mode test yet |
| iOS Debug build | Passed, 11 warnings | `bitrig build` |
| iOS Release build | Passed, 11 warnings | `bitrig build -configuration Release` |
| Full regression after changes | **Passed**, exit 0, 342 PASS | `/tmp/sec-checks4.log` |
| Bitrig iOS preview | **Passed** | `bitrig preview -platform iOS`, log `2026-12-14T23-26-07-f5d072a7` |
| Runtime snapshot allowlist | Not Run | Source-contract test passes; runtime model fixture not built |
| MCP tool runtime contract | Verified | in-memory MCP client: decisions, questions, history |

## Build warnings

Debug and Release build with **11 warnings**, down from 13 at the review base.
Two were fixed: the unnecessary `await` in `LibraryPDFThumbnail` and the
`onComplete`/`onFailure` mismatch at two `RecordStore.saveMeetings` call sites.
The remaining 10 are iOS 26 deprecations in `PlaceNameResolver`,
`JournalMapSheet`, `JournalPlacePicker` (MapKit placemark/geocoder) and two
authentication-anchor fallbacks, plus one AppIntents metadata warning. None is
suppressed.

## Release readiness

- `PrivacyInfo.xcprivacy` is present in `Memora.app` and both extension bundles
  after a Debug build. The final Debug/Release builds both succeed with 11
  warnings.
- No tracking and no collected-data declarations; UserDefaults, file timestamp
  and disk-space reasons are declared.
- Usage strings are present for Bluetooth, local network, calendars, camera,
  contacts, Face ID, health, location, microphone, photos and speech.
- `MemoraGoogleClientID`, `MemoraFirebaseAPIKey`, `MemoraIntelligenceURL` and
  `MemoraMarketplaceURL` are empty; the app reports those services as
  unconnected.
- Debug routes are guarded by `#if DEBUG`.
- OSS licenses remain in `App/Resources` and `docs/THIRD_PARTY.md`.
- **Review Required**: `NSLocationAlwaysAndWhenInUseUsageDescription` remains
  for retired automatic journal logging; the current UI has no reachable enable
  control.

## Not verified

- Physical device, Apple sign-in, QR camera.
- Real Bridge on a second Mac.
- Paged 500+ sync (not implemented).
- Agent cancellation/timeout (not implemented).
- VoiceOver and Reduce Motion.
