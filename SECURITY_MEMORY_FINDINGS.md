# Security and memory findings

Date: 2026-12-14
Baseline: `9232498f`

## P0

### F1. Unauthenticated pairing-code issuance

- **Cause**: `POST /v1/pairing/start` ran before authentication and accepted
  `workspaceId` from the request body.
- **Impact**: any network client could create a code and choose a workspace;
  the code could then be completed into a device token.
- **Fix**: removed the HTTP start route. Codes are issued only by the Mac CLI
  (`node src/main.js pair`). The iOS app never called the route.
- **Verification**: HTTP start returns 401; CLI-issued code completes; reuse and
  expiry are rejected. Bridge tests 9/9.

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

- **Status**: Verified for atomic staging. The iOS client starts a sync session
  with a `syncID` and total batch count, stages byte-aware batches into
  `mirror_sync_items`, and finalizes only after every batch is received. The
  finalize transaction upserts the whole snapshot and deletes missing items
  using the staged keep set. A partial or failed session is invisible and does
  not delete existing data. Disabling sharing cancels staged sessions.
- **Residual**: the iOS client generates a new `syncID` on retry; it does not
  persist a resumable cursor. Abandoned sessions are cleaned after one hour.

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

- **Status**: Not implemented. The Bridge job API exists; the app still needs
  persistent job IDs, reconnect, idempotent result save and cancel.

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
- **Fix**: content items are built first; `noRecords` is thrown only when the
  selected allowlist produces no item. Project rows are added only after at
  least one content item exists.
- **Verification**: source contract test and build; a runtime document-only
  fixture is Not Run.

### F14. Privacy manifest was missing

- **Cause**: no `PrivacyInfo.xcprivacy` was bundled.
- **Fix**: added manifests to the app, Widget Extension and Share Extension
  bundles. They declare no tracking, no collected data, and the required-reason
  APIs actually used: UserDefaults (`CA92.1`), file timestamps (`C617.1`) and
  disk space (`E174.1`). The built `.app` and both `.appex` bundles contain the
  file.
- **Residual**: the app still declares `NSLocationAlwaysAndWhenInUseUsageDescription`
  for the retired automatic journal logging path. The current UI has no
  reachable enable control; review the declaration before App Review.

## P2

- Documents/People visual audit.
- VoiceOver, Reduce Motion, physical-device sign-in and QR camera.
- Full model-quality comparison.
