# Security, reliability and release progress

Date: 2026-12-15
Branch: `main` only (no new branches or worktrees created)
Review base: `ed4315cf`
Statuses: Not Started / In Progress / Implemented / Verified / Blocked / Not Run

Verification levels: L1 source, L2 static/compile, L3 unit, L4 integration
(production code + real SQLite/MCP), L5 E2E, L6 simulator, L7 physical device.
A lower level is never reported as a higher level.

## Phase 0 — Git and baseline

- **GIT-01 Main-only development rule**
  - Priority: P0
  - Status: **Verified**
  - Root cause: workflow and supervisor docs still described feature branches/worktrees; `main` was checked out in a linked worktree while the active tree was detached.
  - Implementation: added mandatory Git rules at the top of `AGENTS.md`; audited docs, rollback guides, prompts and automation; removed branch-creation/switching instructions; supervisor now refuses a non-`main` checkout and validates main again before apply; active workspace switched to `main`; no branch was created.
  - Acceptance: every commit/push targets `main`; no `switch -c`/`checkout -b`/new worktree workflow remains; supervisor tests pass.
  - Test evidence: `python3 tools/supervisor/test_runner.py` → 12/12 OK; branch audit below; `git rev-parse --abbrev-ref HEAD` = `main`.
  - Commit: `dd9d0aa7`
  - Remaining risk: existing worktrees on external SSD remain until the user removes them.
- **GIT-02 Existing branch audit**
  - Priority: P0
  - Status: **Verified**
  - Root cause: old branches could contain unmerged work.
  - Implementation: compared every local/remote branch with `main` (`git rev-list`, `git cherry`, patch/file comparison). `feat/askai-integrated-scenarios` has 11 unique commits, but every product change is superseded by `main` (`AIPluginExecutionPolicy+Selection`, `ArtifactExportFile`, transport/test hooks, expanded scenario checks); its two helper scripts were linked-worktree build tools replaced by Bitrig builds. The four other branches with unique commits are old candidates/cherry-picks already represented on `main`; all remaining branches are behind `main` with zero unique commits.
  - Acceptance: no required product change is missing; deletion candidates reported, nothing deleted.
  - Test evidence: branch comparison recorded in `SECURITY_MEMORY_HANDOFF.md`.
  - Commit: `dd9d0aa7`
  - Remaining risk: remote deletion is intentionally left to explicit user approval.
- **BASE-01 Baseline**
  - Priority: P0
  - Status: **Verified**
  - Test evidence: review base Debug/Release succeeded; full regression exit 0; Bridge tests 5/5.
  - Remaining risk: old 342 “PASS” line count is a runner-output metric, not a test-coverage target.

## Phase 1 — P0 sync, sharing policy and privacy

- **P0-SYNC-01 Atomic full sync without the legacy 500-item/2 MB cap**
  - Priority: P0
  - Status: **Verified (L3/L4)**
  - Root cause: the bridge re-aggregated staged batches and passed them to `applySnapshot`, which enforced 500 items / 2 MB and failed after the iOS client had already split the payload.
  - Implementation: `bridge/src/sync.js` finalizes directly from SQLite staging columns inside one transaction; no JSON snapshot reconstruction or legacy API call. Request limit (500 items / 500 deletions / 2 MB per batch) is separate from session limits (5,000 items / 128 MB / 1,000 batches). Counts above limits are rejected, never truncated. Added session count, TTL/result cleanup, workspace checks, and per-session staging cleanup.
  - Acceptance: 0, 1, 500, 501, 1,000 and 5,000 items finalize; >2 MB total finalizes when batches stay bounded; Japanese long text and >limit counts are handled; partial sessions are invisible.
  - Test evidence: Bridge Node tests 29/29:
    - `sync sessions accept 0, 1, 500, 501, 1,000 and 5,000 items`
    - `sync sessions accept more than 2 MB total while each batch stays bounded` (100,000-char Japanese text; 30 items = >9 MB raw UTF-8)
    - `sync rejects counts, batches and deletions above the limits without truncating`
    - `sync sessions survive a restart and stay inside their workspace`
    - `BridgeSyncPlannerChecks` (0/1/500/501/1,000/5,000 client batching; long Japanese; 1,200 deletions; 15 batches for 5,000 items)
  - Commit: `6f5e844b`
  - Remaining risk: 10,000/50,000 items are outside the 5,000 product cap and were not benchmarked.
- **P0-SYNC-02 Idempotency, ordering, conflict, stale sessions, final retry and disable**
  - Priority: P0
  - Status: **Verified (L3/L4)**
  - Root cause: duplicate/out-of-order batches, stale sessions and response loss could overwrite newer state or revive revoked sharing.
  - Implementation: batch payload hashes make duplicate sequences idempotent and changed payloads `batch-conflict`; reversed order is accepted; items duplicated across batches with different data conflict; session generation rejects older finalized sessions; stale policy revision rejects; disable is idempotent at the same revision and clears sessions/results; re-enable requires a strictly newer revision; finalized results return idempotently (`alreadyFinalized`) when finalize is retried; `/v1/mirror/sync/status` reports missing/received sequences; expired sessions and old results are purged.
  - Acceptance: failure/retry/conflict cannot delete existing data or resurrect revoked access; each case has a real test.
  - Test evidence: Node tests `empty full sync removes old mirror items and finalize is retry-safe`, `sharing can be re-enabled only with a newer revision; stale sessions cannot revive it`, `newer session wins and an older pending session cannot overwrite it`, `sync batches are idempotent, order-independent and conflict on changed payloads`, `sync status reports missing sequences after interrupted batches and resumes`, `sync sessions expire and are cleaned up`, `sync HTTP routes authenticate, expose status and map conflicts`; sharing snapshot tests through MCP.
  - Commit: `6f5e844b`
  - Remaining risk: none identified at protocol level; client network loss was tested through state/retry helpers, not a real poor-network device run.
- **P0-SHARE-01 Policy change is access control, not display preference**
  - Priority: P0
  - Status: **Verified (L3)**
  - Root cause: toggling summaries/transcripts/notes/Knowledge/tasks/documents/people or folders did not bump policy revision or trigger Bridge revocation; old mirror content remained readable until a manual sync.
  - Implementation: every access-control field is in `policyFingerprint`; any change automatically bumps `policyRevision`, clears the confirmed digest and sets `pendingRevocation` + `pendingSync`; turning off sets persisted `pendingRemoval`. Enforcement always calls authenticated `/v1/mirror/disable` first, then advances revision strictly and rebuilds. `enforceSharingPolicy` serializes concurrent UI/app events; a changed revision aborts an in-flight sync before finalize and restarts enforcement. Manual and automatic paths share the same state machine. UI shows a pending warning until Bridge confirms.
  - Acceptance: all category/folder changes produce a new revision, revoke first and never report success before confirmation.
  - Test evidence: `BridgeSharePolicyChecks` passed; Node re-enable/disable/revocation tests; contract test updated; UI screenshots at 375/393/440.
  - Commit: `6f5e844b`
  - Remaining risk: source-data-triggered detection (below) runs when app foregrounds/refreshes or sharing opens, not via a continuous background watcher.
- **P0-SHARE-02 Source deletion, replacement and privacy classification change**
  - Priority: P0
  - Status: **Implemented + L4 snapshot/planner tests; live app-to-Bridge reconnect E2E Not Run**
  - Root cause: local source deletion or reclassification could leave previously shared copies on the Bridge until a manual sync.
  - Implementation: `BridgeSyncManifest` persists only item IDs and one-way item hashes after each confirmed sync. On every policy pass the full snapshot is compared with the manifest: removal of any previously shared item (including a source becoming sensitive/excluded) triggers `requestContentPolicyRefresh()` (revision bump, revoke first, rebuild full); additions/changes without removals use delta sync. Manifest is cleared on disable, reconnect, revocation and content policy refresh.
  - Acceptance: removed/excluded items cannot survive on Bridge after enforcement; policy changes never become delta-only.
  - Test evidence: `BridgeSyncPlannerChecks` stable digest/delta/tombstone tests; `BridgeSnapshotChecks` sensitive/folder/removed expectations; production snapshots verified through MCP. Actual app process + live Bridge network reconnect is Not Run.
  - Commit: `6f5e844b`
  - Remaining risk: no physical-device/second-Mac network-loss test.
- **P0-SHARE-03 Empty snapshot and document-only sharing**
  - Priority: P0
  - Status: **Verified (L4)**
  - Root cause: `BridgeSnapshotError.noRecords` rejected valid empty/document-only scopes, leaving old Bridge data behind or blocking document-only users.
  - Implementation: empty allowlist returns a valid full snapshot with `items: []`; full finalize removes all old mirror items. Projects are added only when at least one shared item references them, so an empty project name is never shared alone.
  - Test evidence: production snapshots `documents_only` and `empty` verified through MCP; Node empty-sync test removes old items; `BridgeSharePolicyChecks`.
  - Commit: `6f5e844b`
  - Remaining risk: none identified.
- **P0-SHARE-04 Offline removal/revocation retry**
  - Priority: P0
  - Status: **Implemented + persistence/UI verified (L3/L6); live offline reconnect E2E Not Run**
  - Root cause: stop request could be lost if the Bridge was unreachable.
  - Implementation: setting off/revocation persists `pendingRemoval`/`pendingRevocation` + revision in UserDefaults; `.refresh()` and foreground enforcement retry disable; success clears only after server confirmation; UI keeps honest `削除待ち`/pending copy and logical-vs-physical wording.
  - Test evidence: `BridgeSharePolicyChecks` reload round-trip; Node idempotent disable/revision test; screenshots `bridge-sharing-off-375.png`, `bridge-sharing-copy-{375,393,440,dark-375,xxxl-375}.png`.
  - Commit: `6f5e844b`
  - Remaining risk: real offline Bridge reconnect needs a second Mac/device (Blocked environment).
- **P0-PRIVACY-01 Retired always-location permission**
  - Priority: P0/P1 release
  - Status: **Verified (L1/L2/L3)**
  - Root cause: `NSLocationAlwaysAndWhenInUseUsageDescription` remained after the automatic journal logger was retired; `AutoLocationLogger` still contained an always-authorization request path.
  - Implementation: removed the Always key from `Project.json`; removed always-location requests/enabling from `AutoLocationLogger` while preserving stored journal data, inbox import and existing station/visit persistence methods; kept accurate `NSLocationWhenInUseUsageDescription` for manual place lookup. Built Info.plist contains only When-In-Use.
  - Test evidence: Debug/Release build; built Info.plist inspection; `run-location-persistence-checks.py` passed; full regression passed.
  - Commit: `f0f79196`
  - Remaining risk: Debug-only diagnostics still name the retired automatic logger; it cannot enable collection.

## Phase 2 — Knowledge scope, persistent and delta sync

- **P1-KNOWLEDGE-01 Unified source/evidence scope across Knowledge originals**
  - Priority: P1
  - Status: **Verified (L3/L4)**
  - Root cause: Knowledge sharing depended on meeting IDs, excluded project sources/notes/documents/tasks/people, and could leak evidence from an unshared folder or category.
  - Implementation: `BridgeMemorySnapshot` builds allowed original sets for meetings, project sources (PDF/web/YouTube/images/notes/etc.), generated documents, tasks and people using folder/subfolder expansion, non-sensitive filtering, sample exclusion and privacy. Knowledge is included only when every origin ID is allowed and the existing `KnowledgeAccessPolicy.allows` accepts all resolved evidence; evidence requires the corresponding content category to be enabled (meeting evidence requires transcripts, note evidence requires notes, source/document evidence requires documents, task/person evidence requires tasks/people), so turning a category off cannot leak through Knowledge/evidence/history. Events and evidence rows use the same policy. Indexed dictionaries replace repeated full scans.
  - Acceptance: all toggles/folder combinations produce both expected items and MCP denials without sensitive/out-of-scope content.
  - Test evidence: `BridgeSnapshotChecks` generates **12 production snapshots**; `snapshot-mcp-check.mjs` applies each through real sync SQLite and verifies required and forbidden items/strings through actual MCP tool responses. Scenarios include all off/default, all on, folder A + subfolder, folder B, summaries off, transcripts off + knowledge on, notes off/on, documents-only, empty, people/tasks, unfiled.
  - Commit: `6f5e844b`
  - Remaining risk: Knowledge item without evidence/source IDs is intentionally excluded; real user data variety is not exhaustively sampled.
- **P1-SYNC-01 Persistent sync session, status, resume and restart**
  - Priority: P1
  - Status: **Verified (L3/L4 protocol/planner; live app-restart E2E Not Run)**
  - Root cause: every retry created a new syncID and started from batch 0.
  - Implementation: client persists `BridgeSyncSession` (`syncID`, digest, totalBatches, timestamps, sent sequences) and `BridgeSyncManifest` metadata (no bodies); server `/v1/mirror/sync/start` resumes matching sessions and returns received/missing sequences; `/status` reports progress incl. finalized result; finalize result is idempotent after response loss; expired/unknown sessions restart safely; changed snapshot digest starts a new session with `supersede`; exponential retry backoff for transient network/rate-limit errors.
  - Test evidence: Node `sync sessions survive a restart...`, status/resume/expiry/finalize-http tests; `BridgeSyncPlannerChecks` digest stability and delta; `BridgeSharePolicyChecks`; `BridgeJobStoreChecks` SQLite persistence. Live simulator restart against a running Bridge is Not Run.
  - Commit: `6f5e844b`
  - Remaining risk: real network interruption/relaunch with a live Mac Bridge not executed.
- **P1-SYNC-02 Delta sync with safe fallback**
  - Priority: P1
  - Status: **Verified (L3/L4 protocol/planner; live E2E Not Run)**
  - Root cause: unchanged thousands of items were sent on every sync.
  - Implementation: server stores `mirror_generation` and session `mode/base_generation`; delta sessions apply only sent items/explicit tombstones, preserve unsent mirror items and require matching active policy revision/generation. Client manifest compares item hashes and sends changed/new items plus tombstones for removed IDs; `delta-base-mismatch` clears manifest and falls back to full sync; zero generation/policy change never uses delta.
  - Test evidence: Node delta test (only changed/tombstones, unsent survive, wrong base, disabled, race with newer full); `BridgeSyncPlannerChecks` 5,000 baseline → 2 changed/new + 1 tombstone, removal tombstones, zero-generation fallback.
  - Commit: `6f5e844b`
  - Remaining risk: live multi-device concurrent delta not run; single-device conflict is tested.
- **P1-PERF-01 Scale/performance evidence**
  - Priority: P1
  - Status: **Partially Verified / Not Run**
  - Root cause: need evidence that thousands of records do not stall sync/snapshot.
  - Implementation/test: 5,000-item production planner and server sync tests pass; snapshot uses indexed lookups instead of repeated full evidence/event scans; long Japanese payload and >2 MB total tested.
  - Remaining: 10,000/50,000 item benchmarks are outside the 5,000 product cap and Not Run; real device memory/CPU and 30/60/120-minute summary latency Not Run.

## Phase 3 — External AI jobs and quality

- **P1-JOBS-01 Bridge Job API reliability**
  - Priority: P1
  - Status: **Verified (L3)**
  - Root cause: job recovery/cancel/delete/idempotency/result reuse needed explicit behavior and tests.
  - Implementation: node tests cover completed idempotency across queue restart, running→`bridge-restarted` failure on reopen, queued/running cancellation, delete; terminal jobs older than 7 days are pruned; existing process group SIGTERM/SIGKILL and UTF-8 tests remain.
  - Test evidence: Bridge Node 29/29 (includes `jobs recover across restarts, cancel queued/running work and delete idempotently`, timeout SIGKILL, split UTF-8).
  - Commit: `6f5e844b`
  - Remaining risk: no real long-running second-Mac job tested.
- **P1-JOBS-02 iOS uses Job API with durable ID, polling, reconnect and idempotent result retrieval**
  - Priority: P1
  - Status: **Implemented + persistence/compile checks (L2/L3); live Bridge polling E2E Not Run**
  - Root cause: `CloudAIService` called synchronous `/v1/chat/completions`; background suspension/interruption lost the running request.
  - Implementation: for `llm.isBridge`, `CloudAIService.streamedAnswer`/`complete`/`completeStreaming` route through `BridgeJobRunner` using `/v1/jobs` with deterministic request key/idempotency key, persisted `BridgeJobRecord` (SQLite, no prompt/answer stored), exponential polling backoff, GET result re-fetch, 404 re-enqueue, failed/cancelled cleanup, `DELETE` on explicit context invalidation, keeping the job on app-task suspension so Bridge continues; existing summary fingerprint/pending-job guards ensure one idempotent save. Any Bridge-backed summary/Ask AI/other complete call uses the same job API without a parallel summary pipeline.
  - Test evidence: `BridgeJobStoreChecks` passed (SQLite reopen, single row/key, removal, terminal expiry); Debug/Release build; Node job API tests; cloud session checks compile with fixture stub.
  - Remaining risk: real foreground/background/restart cycle against a live Bridge and physical device is Not Run; explicit app-task cancellation while record deletion happens may leave the remote job to its bounded timeout rather than immediate DELETE.
- **P1-QUALITY-01 Summary quality and evaluation regression**
  - Priority: P1
  - Status: **Offline Verified (L3); real-model comparison Blocked**
  - Implementation: added fixture stub only for host harness; fixed `tools/evaluation/build-native.sh` missing `SummarySourceSegmentID.swift` so native orchestration evaluation compiles again.
  - Test evidence: generation fixture audit 13 cases / 0 failures; evaluation tests `29 passed, 18 subtests passed`; `run-summary-evaluation-checks.py` exit 0 incl. native seven-way mock orchestration/SSE/SQLite and 197 pinned offline records; zero external API requests. No real provider credentials were used.
  - Commit: `6f5e844b`
  - Remaining risk/Blocked: 30-case-plus real-model before/after quality, long meeting token/latency/memory measurements need provider key and paid budget; not claimed.
- **P1-RELEASE-01 Privacy, configuration and App Store readiness**
  - Priority: P1
  - Status: **Implemented/Verified locally; store submission Review Required**
  - Implementation/audit: privacy manifests declare no tracking/collected data and required-reason categories UserDefaults/FileTimestamp/DiskSpace; verified in built app and both extensions; usage strings reviewed; Always-location removed; provider URLs/client IDs remain empty and UI reports unconfigured; Debug routes guarded; licenses retained. Apple sign-in capability is local-only; no placeholder account.
  - Test evidence: Debug/Release build; Info.plist/PrivacyInfo inspection; release readiness audit in `SECURITY_MEMORY_VALIDATION.md`.
  - Remaining: final App Store Connect privacy answers and real device sign-in provisioning require account access (Blocked/Review Required).
- **P1-AUTH-01 External authentication providers**
  - Priority: P1
  - Status: **Blocked**
  - Evidence: Apple device provisioning/Apple ID absent; Google/email OAuth/Firebase/backend absent; Claude Code `ANTHROPIC_API_KEY` absent. Honest local failure/disabled state retained.
  - Remaining risk: cannot be resolved in this environment.

## Phase 4/5 — UI, warnings, final validation

- **P2-UI-01 Native UI and responsive maintenance**
  - Priority: P2
  - Status: **Verified for changed sharing copy at 375/393/440 Light, 375 Dark and 375 AX XXXL (L6); VoiceOver/Reduce Motion Not Run for this change**
  - Implementation: minimal footer/state logic updates only; no redesign; existing Form/Liquid Glass/navigation preserved.
  - Test evidence: `run-native-polish-checks.sh` exit 0; `run-ui-copy-checks.sh` 0 blockers/0 warnings; `run-responsive-layout-checks.sh` exit 0; screenshots `docs/native-polish/after/bridge-sharing-copy-*.png`.
  - Commit: `6f5e844b` (code), docs screenshot commit.
  - Remaining risk: VoiceOver, physical device, keyboard sheet interaction not re-run for this copy-only change.
- **P2-WARN-01 Build warnings**
  - Priority: P2
  - Status: **Verified**
  - Root cause: 11 warnings were MapKit/authentication-anchor deprecations plus a toolchain metadata warning.
  - Implementation: migrated geocoder to `MKReverseGeocodingRequest`, MapKit items to `location`/`address`, map opening to `MKMapItem(location:address:)`; removed deprecated empty auth anchor fallback; no suppression.
  - Test evidence: Debug and Release both `BUILD SUCCEEDED`, **1 warning** (down from 11). Remaining warning: `appintentsmetadataprocessor` on Widget Extension reports no AppIntents framework dependency; the widget has no AppIntents, and the processor is invoked by Xcode anyway. Recorded as toolchain/SDK cause.
  - Commit: `f0f79196`
  - Remaining risk: none in app source; toolchain warning remains observable.
- **P2-TEST-01 Test quality and regression**
  - Priority: P2
  - Status: **Verified**
  - Implementation: added real-count sync tests, production snapshot→MCP integration, policy persistence checks, planner/delta checks, job recovery/cancel tests, job store SQLite checks; corrected native evaluation compile list; added fixture stub only to host compile lists.
  - Test evidence: final full regression exit 0 (345 PASS lines); Bridge Node 29/29; Debug/Release success 1 warning; offline evaluation pass; location check pass; native polish/copy/responsive audits pass.
  - Remaining risk: real device/E2E/reconnect/model-quality items listed as Blocked/Not Run.
- **FINAL-01 Integration**
  - Status: **Verified**
  - main HEAD: docs/screenshots commit after `f0f79196` (see final report).
  - Preview: `bitrig preview -platform iOS` success, log `2026-12-15T01-44-45-e8250e45`.
  - No new branches created; working tree clean after docs commit.

## Next steps requiring user or external environment

1. Run a real Bridge on a second Mac and test pairing/offline reconnect/background job/restart with a physical iPhone.
2. Provide Apple ID/provisioning, Google OAuth/Firebase backend, and `ANTHROPIC_API_KEY` if those blocked checks are required.
3. Approve any remote-branch deletions after reviewing the candidate list in `SECURITY_MEMORY_HANDOFF.md`.
4. Run real-model summary quality and 30/60/120-minute latency/memory measurements with an approved provider key/budget.
