# Security and memory changelog

## P0 Bridge pairing

- Removed unauthenticated `POST /v1/pairing/start`.
- Added `PairingGuard` (6 per client / 30 global failures per 5 minutes).
- Validated workspace IDs for pairing and MCP tokens.
- Deleted expired pairing rows before issuing a code.
- Removed the unused pairing URL helper.

## P0 Mirror sharing

- Added `sharing_enabled`, `policy_revision` and `disabled_at` to
  `mirror_meta`, with migration.
- Added authenticated `POST /v1/mirror/disable`.
- Added `workspaceIsActive`; search, item read and project context refuse
  disabled or expired workspaces.
- Added `sharePolicy` to the iOS snapshot and a policy revision.
- Added pending-removal retry and a visible removal section when sharing is off.
- Added MCP token expiry.

## P0 Snapshot scope

- Record body is metadata-only.
- Summaries, notes, transcripts, knowledge, tasks, documents and people are
  independent allowlist entries; notes default off.
- Knowledge requires every source to be in scope; evidence and change events
  must resolve to in-scope sources.
- Standalone tasks are excluded when a folder scope is selected; sensitive tasks
  are excluded.

## P1 Snapshot scope

- Document-only sharing no longer requires a meeting. `noRecords` is thrown only
  when no selected content item exists, and projects are not shared alone.
- The pending-removal copy now says the request is being checked instead of
  assuming the Bridge is offline.

## P1 Release readiness

- Added `PrivacyInfo.xcprivacy` to the app, Widget Extension and Share
  Extension.
- Audited usage strings, empty provider configuration, Debug-only routes and OSS
  license locations.
- Recorded the stale Always-location declaration as Review Required.

## P1 Persistence and warnings

- Fixed two `RecordStore.saveMeetings` call sites that passed the failure
  reporter as `onComplete`; failures now report and success does not.
- Removed an unnecessary `await` on a synchronous main-actor check in
  `LibraryPDFThumbnail`.
- Build warnings reduced from 13 to 11. The remaining deprecations are the
  MapKit placemark/geocoder migration and two authentication-anchor fallbacks;
  they are recorded, not suppressed.

## P1 Atomic sync sessions

- Added `mirror_sync_sessions`, batch, item and deletion staging tables.
- Added `/v1/mirror/sync/start`, `/batch` and `/finalize`.
- Finalization commits the whole staged snapshot in one transaction; partial
  sessions are invisible and cannot delete existing data.
- Disabling sharing cancels staged sessions.
- iOS now stages batches and finalizes instead of writing batches directly.

## P1 Paged memory sync

- Removed the 500-item `prefix`; the snapshot supports up to 5,000 items and is
  split into byte-aware batches below the Bridge's 2 MB request limit.
- Intermediate batches send `full: false`; only the final batch sends
  `full: true`, `complete: true` and `keepIDs` for every batch.
- The Bridge merges `keepIDs` when deleting items missing from a full snapshot,
  so a failed intermediate batch cannot delete existing data.

## P1 Process and adapter hardening

- `runProcess` now separates promise settlement from child exit, sends group
  SIGTERM then SIGKILL, decodes UTF-8 with `StringDecoder`, and handles stdin
  errors.
- `JobQueue` fails restart-time running jobs, aborts jobs on stop and refuses
  to publish after cancellation.
- OpenCode denies every tool; Codex remains read-only with an empty home; Claude
  remains `--bare` with an explicit API key only.
- Bridge uses umask `0077`; DB/WAL/SHM are chmod `0600`.

## P1 MCP contract

- Knowledge items use `decision` / `open_question` / `knowledge` kinds.
- `search_knowledge` queries all three.
- `get_decision_history` returns shared `knowledge_event` rows.
- Added `search_notes` and `get_note` for explicitly shared notes.
- Added an in-memory MCP client test for decisions, open questions and decision
  history.


## 2026-12-15 — Release reliability pass (main-only)

- Enforced main-only Git workflow in `AGENTS.md`, docs, prompts, rollback
  guides and supervisor (main branch required; tests updated; no branch made).
- Audited every existing branch; askai branch superseded by newer main code;
  deletion candidates reported in `SECURITY_MEMORY_HANDOFF.md`.
- Rewrote sync finalize to apply directly from normalized staging columns in
  one transaction; separated request/session limits; rejected over-limit
  batches/counts; added status/resume, idempotent finalize result, expiry and
  cleanup; added 5,000-item, >2 MB, long Japanese, duplicate, reversed order,
  conflict, race, disable/re-enable and retention tests.
- Made all sharing policy fields access-control changes: automatic revision,
  persisted pending removal/revocation/sync, disable-first rebuild, serialized
  enforcement and revision-safe abort; manifest-only item hashes detect
  removed/reclassified source items and trigger revoke-and-rebuild.
- Extended Knowledge sharing across meeting, source, note, document, task and
  person originals with real `KnowledgeAccessPolicy`; disabled category cannot
  leak via evidence/history; indexed lookups. Added 12 production snapshot
  scenarios verified through real MCP tool responses.
- Added persistent client sync session + manifest, status endpoint, delta sync,
  generation/base checks, tombstones and full-sync fallback; added client
  planner tests for 5,000 items/long bodies/deletions/delta.
- Routed Bridge models through `/v1/jobs` from CloudAIService with persisted job
  IDs (SQLite, no prompt/answer stored), deterministic idempotency keys,
  polling backoff, reconnect/restart refetch, cancel/cleanup and suspend-safe
  behavior; server prunes terminal jobs after 7 days; added recovery/cancel
  tests and job store checks.
- Retired Always-location permission/request while preserving journal data;
  migrated MapKit/authentication-anchor deprecations; build warnings 11 → 1
  (remaining toolchain widget metadata warning).
- Fixed native evaluation build list (`SummarySourceSegmentID.swift`); all
  offline eval/native mock checks pass. Real model evaluation remains Blocked.
- Final validation: Bridge 29/29, full regression exit 0/345 PASS, Debug and
  Release success/1 warning, preview refreshed, screenshots 375/393/440/Light/
  Dark/AX XXXL recorded.
