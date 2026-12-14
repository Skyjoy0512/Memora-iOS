# Security and memory findings

Date: 2026-12-15
Baseline: `9232498f` / review base `ed4315cf`

## P0

### F1. Unauthenticated pairing-code issuance

- **Cause**: `POST /v1/pairing/start` ran before authentication and accepted
  `workspaceId` from the request body.
- **Impact**: any network client could create a code and choose a workspace;
  the code could then be completed into a device token.
- **Fix**: removed the HTTP start route. Codes are issued only by the Mac CLI
  (`node src/main.js pair`). The iOS app never called the route.
- **Verification**: HTTP start returns 401; CLI-issued code completes; reuse and
  expiry are rejected. Bridge tests 29/29 at final validation.

### F2. Pairing attempts were limited only per IP

- **Cause**: the generic 60-second, per-IP rate limiter was the only guard on
  code completion.
- **Impact**: distributed clients could attempt many 8-digit codes; a single
  client could also keep trying within the limit.
- **Fix**: `PairingGuard` adds 6 failed attempts per client and 30 failed
  attempts globally per 5 minutes. Successful pairing is not counted.
- **Residual**: the counter is in memory and resets when the process restarts.
  A restart cannot be triggered by an unauthenticated request, but this is not
  a durable distributed limiter.

### F3. Sharing OFF hid the deletion action

- **Cause**: the sync section, including the empty-snapshot branch, was only
  rendered while sharing was enabled.
- **Impact**: the person could stop sharing but could not trigger or confirm the
  Bridge-side deletion from the UI.
- **Fix**: an authenticated `POST /v1/mirror/disable` route revokes the mirror,
  marks all items deleted and expires the workspace. The UI keeps a removal
  section visible when sharing is off, with a pending-removal state and retry.
- **Residual**: stopping while the Bridge is offline leaves the Mac copy
  readable until the next successful connection. The UI says so and retries.

### F4. Record body leaked summaries and notes

- **Cause**: `BridgeMemorySnapshot` put `summaryPreview(meeting)` in every
  record body; the helper returned summary or notes even when summary sharing
  was off. Notes had no share switch.
- **Impact**: turning summaries off did not stop the first 1,000 characters of a
  summary or note from being sent.
- **Fix**: record body is metadata-only (`""`); summaries are separate items
  behind `includeSummaries`; notes are a separate `note` item behind
  `includeNotes`, default off.

### F5. Knowledge could include out-of-scope evidence

- **Cause**: knowledge items were included if any source was in scope, and every
  evidence row was sent without checking its source.
- **Impact**: a multi-source knowledge item could carry evidence from a folder
  or record outside the selected sharing scope.
- **Fix**: knowledge is included only when all source IDs are in scope; each
  evidence row must resolve to an in-scope source. Change events follow the
  same rule.

### F6. MCP ignored share expiry

- **Cause**: `workspaceStatus` reported `expired`, but `searchItems`, `getItem`
  and `projectContext` did not check it.
- **Impact**: an expired mirror remained readable through MCP.
- **Fix**: `workspaceIsActive` gates all read paths; disabled or expired
  workspaces return no items and `not_found`.

## P1

### F7. 500-item snapshot cap could look like deletion

- **Status**: **Fixed and Verified**. The iOS client splits work into bounded
  batches; the Bridge stages normalized columns and finalizes directly from the
  staging table in one SQLite transaction, not through `applySnapshot` or a
  reconstructed JSON snapshot. Request limits (500 items / 500 deletions /
  2 MB) are separate from session limits (5,000 items / 128 MB / 1,000 batches);
  over-limit data is rejected, never truncated. Partial/failed sessions are
  invisible and cannot delete existing data; disable cancels them.
- **Residual**: client retry persistence and delta sync are addressed in F19;
  10k/50k benchmarks remain out of the 5,000 cap and Not Run.

### F8. MCP knowledge kinds did not match iOS data

- **Cause**: iOS sent every knowledge item as `kind: "knowledge"`, while MCP
  `get_decisions` and `get_open_questions` query `decision` and `open_question`.
- **Fix**: decisions/open questions now use those kinds; `search_knowledge`
  queries all three; change events use `knowledge_event`. An in-memory MCP
  client test verifies `get_decisions`, `get_open_questions` and
  `get_decision_history`.

### F9. Agent timeout/cancel could leave a child running

- **Cause**: the timeout handler settled the promise and then skipped SIGKILL
  because the promise was already settled; UTF-8 chunks were decoded
  independently.
- **Fix**: process settlement and child exit are separate. A timed-out or
  cancelled child receives group SIGTERM and, if still alive after two seconds,
  SIGKILL. The output uses `StringDecoder`; stdin EPIPE is handled. `JobQueue`
  marks restart-time running jobs failed, aborts running jobs on stop, and
  refuses to publish a result after cancellation.
- **Verification**: Node tests cover a SIGTERM-ignoring child being killed and
  split UTF-8 output; 14/14 Bridge tests pass.

### F10. iOS job polling/reconnect

- **Status**: **Implemented** (L2/L3 store checks); live Bridge polling E2E Not
  Run. `CloudAIService` routes Bridge models through `/v1/jobs` with durable
  SQLite job IDs, deterministic idempotency keys, exponential polling backoff,
  result re-fetch after reconnect/restart, terminal cleanup and suspend-safe
  behavior. Server job recovery/cancel/delete/retention is **Verified** by Node
  tests. See F20.

### F11. Bridge state files were not explicitly private

- **Cause**: SQLite and WAL files followed the process umask; the default could
  leave them group/world-readable.
- **Fix**: `main.js` sets umask `0077`; `openDatabase` chmods the database, WAL
  and SHM to `0600`.
- **Residual**: backups and copies made by other tools inherit their own
  permissions.

### F12. OpenCode denied only a subset of tools

- **Cause**: the adapter's permission object denied edit/bash/webfetch/external
  directory but not read/glob/grep/list/task/question/LSP/skill.
- **Fix**: every permission key, plus `"*": "deny"`, is denied. The adapter
  still receives its prompt inline and needs no tool.

### F13. Record persistence failure was reported on success

- **Cause**: `RecordStore.saveMeetings` has separate `onFailure` and
  `onComplete` closures. Two call sites passed the failure-reporting closure as
  an unlabeled trailing closure, which Swift matched to `onComplete`.
- **Impact**: a failed record save did not show the persistence failure; a
  successful save called the failure reporter.
- **Fix**: both call sites pass `onFailure:` explicitly and keep their real
  `onComplete:` work.
- **Verification**: Debug build; the persistence check suite remains in the full
  runner.

### F15. Snapshot refused document-only sharing

- **Cause**: `BridgeMemorySnapshot` threw `noRecords` whenever the selected
  meetings were empty, even when documents, standalone tasks or other selected
  data existed.
- **Fix**: removed `noRecords`; an empty allowlist is a valid empty snapshot
  that removes old mirror data; projects are emitted only when referenced by at
  least one selected item.
- **Verification**: **Verified (L4)**. Production snapshots `documents_only` and
  `empty` are synced through real SQLite and verified through MCP responses;
  Node empty full-sync test removes old items.

### F14. Privacy manifest was missing

- **Cause**: no `PrivacyInfo.xcprivacy` was bundled.
- **Fix**: added manifests to the app, Widget Extension and Share Extension
  bundles. They declare no tracking, no collected data, and the required-reason
  APIs actually used: UserDefaults (`CA92.1`), file timestamps (`C617.1`) and
  disk space (`E174.1`). The built `.app` and both `.appex` bundles contain the
  file.
- **Resolved 2026-12-15**: `NSLocationAlwaysAndWhenInUseUsageDescription` and
  the always-authorization request path were removed. `NSLocationWhenInUseUsageDescription`
  now describes manual journal place/exclusion lookup only; stored journal
  data and inbox import remain intact. Verified in built Info.plist and
  location persistence checks.

### F16. Sharing settings were not access control (P0)

- **Cause**: toggles/folder selection changed local UI state only; the Bridge
  kept previously shared data until a manual sync, and source deletion/privacy
  changes were not treated as revocation.
- **Fix**: all policy fields form a fingerprint, increment revision, persist
  pending removal/revocation/sync and start with authenticated disable; rebuild
  uses a strictly newer revision. Serialized enforcement aborts in-flight sync
  on revision change. Source removals detected from the persisted item-hash
  manifest trigger the same revoke-and-rebuild path. Disable is idempotent;
  re-enable at the same/stale revision is refused.
- **Verification**: `BridgeSharePolicyChecks`, Node disable/re-enable/stale
  tests, 12 snapshot/MCP scenario checks; UI screenshots 375/393/440/Light/Dark/
  XXXL. Live offline reconnect needs a second Mac → **Not Run**.

### F17. Knowledge scope was meeting-only and category leakage (P1)

- **Cause**: Knowledge sharing required meeting IDs, omitted project sources,
  notes, documents, tasks and people, and allowed evidence from non-shared
  categories.
- **Fix**: indexed allowed-original sets across all source types; existing
  `KnowledgeAccessPolicy` applied to every resolved evidence row; source IDs,
  events and evidence must all pass folder/subfolder, privacy, sample and
  category rules. Disabled category evidence cannot enter Knowledge.
- **Verification**: 12 production snapshots verified through MCP responses
  (`run-bridge-snapshot-checks.py`).

### F18. Large sync retry restarted from zero and resent unchanged data (P1)

- **Fix**: persistent sync session metadata + `/sync/status`, idempotent
  finalize result, client manifest delta sync with tombstones and generation
  validation, intermediate request fallback to full sync, exponential backoff.
- **Verification**: Node resume/status/expiry/delta/race tests;
  `BridgeSyncPlannerChecks` 5,000-item delta/batching tests. Live app-restart
  E2E Not Run.

### F19. Job API was not used by iOS (P1)

- **Fix**: durable `BridgeJobStore`, `BridgeJobRunner`, CloudAIService Bridge
  routing, server terminal-job retention (7 days), explicit failure on restart
  for running jobs, cancel/delete tests, no duplicate job for same request key.
- **Verification**: Node 29/29, `BridgeJobStoreChecks`, builds. Live background/
  restart polling against real Bridge Not Run.

### F20. Warning debt and stale permissions (P2)

- MapKit geocoder/placemark APIs migrated; deprecated empty auth anchors
  removed; Always-location retired. Debug/Release warnings 11 → 1 (remaining
  Xcode Widget Extension AppIntents metadata warning recorded, not suppressed).
- Native polish, copy and responsive audits pass; VoiceOver/Reduce Motion/
  physical device remain Not Run.

## P2 / Remaining

- Documents/People visual audit from prior pass remains verified at 375.
- VoiceOver, Reduce Motion, physical-device sign-in, QR camera, second-Mac
  offline reconnect: Not Run/Blocked.
- Real-model quality/latency comparison: Blocked (no provider key/budget).
- 10k/50k item benchmarks: outside 5,000 cap, Not Run.
