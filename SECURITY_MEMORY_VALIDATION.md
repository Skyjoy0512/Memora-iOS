# Security, reliability and release validation

Date: 2026-12-15
Base: `ed4315cf`
Code commits: `dd9d0aa7`, `6f5e844b`, `f0f79196`

## Final results

| Check | Result | Evidence |
|---|---|---|
| Bridge Node tests | **29/29 passed** | `/tmp/bridge-tests-final.log` |
| Full regression runner | **passed, exit 0, 345 PASS lines** | `/tmp/final-checks.log` |
| Debug build | **succeeded, 1 warning** | `/tmp/final-debug.log` |
| Release build | **succeeded, 1 warning** | `/tmp/final-release.log` |
| Bitrig iOS preview | **succeeded** | log `2026-12-15T01-44-45-e8250e45` |
| Native polish / layout audit | **passed** | `/tmp/native-polish-1.log` |
| UI copy audit | **passed, 0 blockers / 0 warnings** | `/tmp/ui-copy-1.log` |
| Responsive layout audit | **passed** | `/tmp/responsive.log` |
| Location persistence check | **passed** | `/tmp/location-final.log` |
| Offline evaluation tests | **29 passed, 18 subtests passed** | `uv run pytest tests -q` → exit 0 |
| Summary evaluation gates | **passed** (offline, zero API requests) | `/tmp/summary-eval2.log`: 197 pinned records, 16 categories, native 7-way mock |
| Generation fixture audit | **13 cases / 0 failures** | `/tmp/native-polish-1.log` |
| Supervisor workflow tests | **12/12 passed** | `python3 tools/supervisor/test_runner.py` |
| Privacy manifests in build | **verified** | `Memora.app`, Widget and Share `.appex` each contain `PrivacyInfo.xcprivacy` |
| Location permission in built Info.plist | **verified** | only `NSLocationWhenInUseUsageDescription`; Always key absent |

## P0 sync evidence (Level 3/4)

- 0, 1, 500, 501, 1,000 and 5,000 items staged and finalized.
- >2 MB total session with 100,000-character Japanese bodies and bounded
  batches; single batch over 2 MB rejected with `snapshot-too-large`.
- >5,000 items / >1,000 batches / >500 deletions rejected, not truncated.
- Duplicate batch idempotent; same sequence changed payload conflict;
  out-of-order sequence accepted; duplicate item across batches conflicts.
- Empty full sync deletes old mirror items; partial session invisible; failed
  finalize leaves existing data intact; disable cancels staged sessions.
- Finalize retry after response loss returns `alreadyFinalized`; status endpoint
  reports received/missing sequences; expired sessions and results cleaned up.
- Newer session wins; older pending session gets `stale-sync-session`;
  sharing cannot re-enable at same revision; disable retry is idempotent;
  re-enable requires newer revision.
- Client planner: 0/1/500/501/1,000/5,000 items → 1..15 bounded batches; 1,200
  deletions chunked; stable digest; delta sends only changed/new/tombstone;
  zero-generation fallback.

## P0/P1 sharing policy and Knowledge evidence (Level 4)

- Production `BridgeMemorySnapshot.make` (real `KnowledgeAccessPolicy` and
  privacy models, fixture model surface) generated **12 snapshots**:
  `all_default`, `all_enabled_all_folders`, `folder_a_all` (includes subfolder),
  `folder_b_all`, `summaries_off`, `transcript_off_knowledge_on`,
  `notes_off_documents_off`, `notes_on_documents_off`, `documents_only`, `empty`,
  `people_and_tasks`, `folder_all_with_unfiled`.
- Each snapshot was synced through real bridge SQLite sync sessions and queried
  through real MCP SDK tool responses. Required item IDs were found through the
  relevant MCP tool; forbidden IDs/strings (sensitive, wrong folder, disabled
  category, sensitive source/person/task, rejected Knowledge, URL query token,
  old sensitive history) did not appear.
- `BridgeSharePolicyChecks`: policy fields bump revision and set revocation +
  sync; toggling off persists removal; stale sync confirmation ignored;
  re-enable requires revoke-then-new revision; content policy refresh; revision
  recovery; persistence and legacy decode.
- Server disable/re-enable tests and MCP expiry/workspace tests cover logical
  revocation and old-session non-revival.

## Jobs, persistence and quality (Levels 2–4)

- Node: completed job result reused across queue restart; running job becomes
  `bridge-restarted` on reopen; queued/running cancel; delete; device isolation;
  idempotent enqueue; old terminal jobs pruned.
- `BridgeJobStoreChecks`: SQLite reopen restores job ID/state; one row per
  request key; removal; terminal expiry; pending cancel retained.
- `BridgeJobRunner.run` implementation is compiled in Debug/Release; host
  `run-cloud-session-checks.sh` uses a fixture stub because it does not exercise
  Bridge jobs. Live polling/reconnect/restart against a running Bridge was
  **Not Run**.
- Offline quality/eval: 13 generation fixture cases 0 failures; `uv run pytest`
  29 passed/18 subtests; native evaluation build fixed by adding
  `App/SummarySourceSegmentID.swift`; seven-way mock orchestration/SSE/SQLite
  passed with zero external requests. Real model quality comparison is
  **Blocked** (no provider key/budget) and not claimed.
- Fixed `tools/evaluation/build-native.sh` and host check compile list with a
  test-only `BridgeJobRunnerStub.swift`; production uses the real runner.

## Build warnings

- Debug and Release: **1 warning**, down from 11 (original baseline 13).
- Fixed: `CLGeocoder` → `MKReverseGeocodingRequest`; MapKit `placemark` →
  `location`/`address`; `MKMapItem(placemark:)` → `MKMapItem(location:address:)`;
  deprecated `ASPresentationAnchor()` fallbacks removed; earlier two
  warnings (unnecessary await, persistence callback mismatch) remained fixed.
- Remaining: Xcode `appintentsmetadataprocessor` warning on **Memora Widget
  Extension** (`no AppIntents.framework dependency found`). The widget target
  has no AppIntents declarations and the processor is invoked by the toolchain;
  source had no warning and nothing was suppressed.

## UI evidence (Level 6 for changed screen)

- Changed sharing screen captured at:
  - `docs/native-polish/after/bridge-sharing-copy-375.png`
  - `docs/native-polish/after/bridge-sharing-copy-393.png`
  - `docs/native-polish/after/bridge-sharing-copy-440.png`
  - `docs/native-polish/after/bridge-sharing-copy-dark-375.png`
  - `docs/native-polish/after/bridge-sharing-copy-xxxl-375.png`
- Existing `bridge-sharing-off-375.png` remains; shell/Form/Liquid Glass layout
  preserved, pending removal copy visible at 375.
- Native polish (`run-native-polish-checks.sh`), copy audit
  (`run-ui-copy-checks.sh`: 2633 UI strings, 0 blockers/warnings) and responsive
  layout audit pass. VoiceOver, Reduce Motion interaction, keyboard sheet flow
  and physical device were **Not Run** for this copy-only change.

## Release readiness audit

- Privacy manifests declare no tracking, no collected data; UserDefaults
  `CA92.1`, FileTimestamp `C617.1`, DiskSpace `E174.1` match observed usage.
- Usage strings cover Bluetooth, local network, calendars, camera, contacts,
  Face ID, health, location (When In Use), microphone, photos, speech.
- Retired Always-location permission removed; `AutoLocationLogger` can no
  longer enable background monitoring or request Always authorization. Stored
  journal entries/inbox import and backup behavior remain.
- `MemoraGoogleClientID`, `MemoraFirebaseAPIKey`, `MemoraIntelligenceURL`,
  `MemoraMarketplaceURL` remain empty; UI says unconfigured instead of showing
  fake success. Debug-only previews remain `#if DEBUG`.
- OSS licenses remain in `App/Resources` and docs.
- **Review Required**: App Store Connect privacy answers and Apple sign-in
  provisioning require account access. Google/email/Firebase/backend absent.
  Claude requires `ANTHROPIC_API_KEY`. Real Bridge second-Mac/device reconnect
  and real-model evaluation are Blocked/Not Run, not verified.

## Status definitions used

- **Verified**: named check actually ran at its stated level.
- **Implemented**: code/build exists, but live/device/external verification is
  Not Run or Blocked (e.g. iOS Job polling live cycle, offline reconnect).
- **Blocked**: needs missing credential, provisioning, account or device.
- **Not Run**: could be run later but was not; never counted as pass.
