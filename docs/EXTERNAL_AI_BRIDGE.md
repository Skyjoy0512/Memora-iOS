# Memora — External AI agents and MCP

Date: 2026-12-15. Security review base: `9232498f` / review base `ed4315cf`. Recovery tags:
`backup/pre-native-polish-2026-12-14` → `d56da350` and
`backup/pre-security-memory-reliability` → `9232498f`.

## 1. Scope and status

The implementation adds a local Mac/Linux service (`bridge/`), a pinned
Bridge connection in the iOS app, a read-only MCP server, and a real local
Apple sign-in path. It does not add a Memora-hosted inference cloud.

| Area | Status |
| --- | --- |
| Existing AI/auth/MCP audit | **Passed** (documented below) |
| Backup tag | **Passed** |
| Apple sign-in code + entitlement + local account | **Implemented; Blocked in simulator** (no Apple ID/provisioned capability) |
| Google / e-mail / cloud account sync | **Blocked** (OAuth/Firebase credentials absent) |
| Local-only use | **Passed** (unchanged) |
| Bridge HTTPS server, pairing, device tokens | **Passed** (Node tests + iOS pairing over pinned TLS); pairing codes are CLI-only |
| Bridge OpenAI-compatible chat | **Passed** (Node tests; iOS connection test returned `OK`) |
| Bridge jobs / idempotency / cancellation | **Verified** on server (Node tests: idempotency, restart recovery, cancel/delete, retention, SIGKILL); iOS Job API client **Implemented** with SQLite ID store (live polling E2E Not Run) |
| Codex adapter | **Passed** (harmless `OK` prompt; usage returned) |
| OpenCode adapter | **Passed** (harmless `OK` prompt; 38 models detected) |
| Claude Code adapter | **Blocked** (requires `ANTHROPIC_API_KEY`; OAuth not reused) |
| iOS registered Bridge model | **Passed** for Ask AI, summary generation, record save, tasks and Knowledge |
| Feature-specific AI map | **Partial/Passed for Ask AI and source-summary selection**; no separate rows for Knowledge/tasks/documents/presentations |
| Memory sharing settings + snapshot | **Verified** (explicit allowlist, notes off default, policy revision, folder+subfolders, all Knowledge source kinds; 12 production snapshots verified through MCP) |
| MCP STDIO server, 20 read-only tools | **Passed** (protocol/registration test; Codex client E2E) |
| Codex → Memora MCP | **Passed** (read `06 要約済み（サンプル）`) |
| OpenCode → Memora MCP | **Passed** (called `search_records`, answered the title) |
| Claude → Memora MCP | **Not Run** (no API key) |
| QR scanner | **Implemented; Not Run** (camera not exercised) |
| Streamable HTTP MCP / Bonjour / Windows / Linux | **Not implemented / Not Run** |
| Sharing-off revocation + expiry | **Verified** locally (Node policy tests, revision checks, iOS pending/retry state; live offline reconnect Not Run) |
| Staged full and delta sync | **Verified** (atomic direct SQL finalize, 5,000-item tests, status/resume, delta + fallback; persistent session/manifest; live app-restart E2E Not Run) |

## 2. Existing implementation audit

- AI engines: `AIEngine`, `AIEngineService`, `CloudAIService`,
  `MeetingSummarizer`, `RegisteredLLM`, `RegisteredLLMStore`.
- Providers/BYOK: `LLMProvider`, `LLMSelection`, Keychain accounts.
- Ask AI: `QuickAIComposer`, `SearchView`, `MemoraModel+AI/Agent`.
- Retrieval/Knowledge: `Memory`, `Knowledge*`, `Summary*`, project access
  policies.
- MCP client: `MCPClient` over the Swift MCP SDK; it is a **client**.
- Existing auth: `AuthView`, `AuthProviderButton`, `MemoraAccount`,
  `FirebaseCommunitySession` (marketplace-only), `GmailService` OAuth.
- Store/workspace/privacy: SQLite `LocalStore`, `RecordPrivacy`,
  `KnowledgeAccessPolicy`, team/CloudKit paths.
- Background: `BGAppRefreshTask`, summary queue.

The Bridge reuses `RegisteredLLM` and the existing cloud request path instead
of adding a second summary pipeline. `FeatureAIModelStore` adds optional
per-feature overrides for meeting summary, Ask AI and source summary; other
features continue through the existing Ask AI/summary configuration. The MCP
server is separate from the existing MCP client.

## 3. Architecture

```
Memora iOS
  └─ BridgeStore / BridgeSettingsView
      └─ pinned HTTPS → bridge (/v1/chat/completions, /v1/jobs, /v1/mirror)
          └─ AgentAdapter: Codex | Claude Code | OpenCode
      └─ RegisteredLLM(custom endpoint, Bridge token account)
          └─ existing CloudAIService → summary / Ask AI / document paths

Codex / Claude Code / OpenCode
  └─ MCP STDIO (MEMORA_MCP_TOKEN, MEMORA_BRIDGE_DIR)
      └─ read-only mirror store
```

The iPhone's SQLite is never opened by the Bridge. The Bridge mirror is built
from `BridgeMemorySnapshot` only after the person enables sharing and selects
data types/folders.

## 4. Authentication

- `AppleSignInService` uses `ASAuthorizationController` with
  `fullName`/`email`; `MemoraAccount` now stores an optional provider
  `userID`. The account is saved only after Apple returns a credential.
- `com.apple.developer.applesignin` is declared in `Project.json`. Provisioning
  was not run. The simulator failed with
  `AuthenticationServices.AuthorizationError error 1000` and the app showed a
  real failure alert; no account was created.
- Google and e-mail remain visibly unconnected. No placeholder account is
  created. `FirebaseCommunitySession` remains marketplace-only.
- The Figma audit confirmed `57:1539`, `57:1564`, `57:1589` are all
  `READY_FOR_DEV`, 393 × 852, with the same Apple/Google/local structure and
  three background photos. The app keeps one verified photo; this is a known
  visual difference, not a missing screen.

## 5. Bridge security controls

- Pairing codes are issued only by the local `pair` CLI; there is no HTTP
  pairing-start endpoint. One-time 8-digit code, five-minute expiry, hashed at
  rest.
- Pairing completion is limited to 6 failures per client and 30 globally per
  five minutes. The counter is in memory.
- Device tokens in Keychain; only SHA-256 hashes on the Mac.
- Self-signed TLS certificate generated locally; pin is shown once and fixed
  in `BridgeTrustStore`/`CloudHTTPTransport` for every Bridge call.
- No shell; fixed executable names and argument arrays. iOS cannot send a
  command, path, environment variable or arbitrary CLI flag.
- Codex: temporary empty `CODEX_HOME` with only `auth.json` linked, read-only
  sandbox, ephemeral session, no user rules, temporary cwd.
- Claude: `--bare`, no tools, no session persistence, explicit API key only.
- OpenCode: `--standalone`, temporary cwd, every permission key denied.
- Job/device/workspace isolation, idempotency, timeout, cancellation and output
  caps. A timed-out child gets group SIGTERM then SIGKILL; split UTF-8 is
  decoded with `StringDecoder`.
- Sharing off: authenticated `/v1/mirror/disable` marks the workspace disabled,
  expires it, cancels staged sessions and marks items deleted. Stale policy
  revisions are rejected.
- Sync sessions stage normalized columns and finalize directly in one SQLite
  transaction; partial sessions are invisible and cannot delete existing data.
  Request limits (500 items / 500 deletions / 2 MB) are separate from session
  limits (5,000 items / 128 MB / 1,000 batches); over-limit input is rejected.
- Every share allowlist/folder change bumps policy revision and persists
  pending removal/revocation/sync; enforcement revokes first through
  `/v1/mirror/disable`, then rebuilds with a strictly newer revision. Source
  deletion/reclassification is detected from the item-hash manifest and takes
  the same path. Disable is idempotent; stale revisions/sessions cannot revive.
- Delta sessions require an active mirror at the exact policy revision and
  generation; changed/new items and tombstones only; base mismatch falls back
  to full sync.
- Mirror reads stop when sharing is disabled or `expiresAt` has passed.
- MCP tokens expire after 30 days by default.
- Bridge state uses umask `0077`; DB/WAL/SHM are `0600`.
- Terminal jobs are retained for 7 days; running jobs become explicit
  `bridge-restarted` failures on reopen.
- Logical revocation only; physical erasure of SQLite/WAL/backups is not
  claimed. No unauthenticated HTTP MCP; no public port guidance.

## 6. MCP tools

Records: `search_records`, `get_record`, `get_transcript`, `get_summary`,
`get_record_evidence`.
Projects/Knowledge: `list_projects`, `get_project_context`,
`search_knowledge`, `get_decisions`, `get_open_questions`, `get_tasks`,
`get_decision_history`.
Notes: `search_notes`, `get_note` (only when explicitly shared).
Documents/Sources: `search_documents`, `get_document`, `search_sources`,
`get_source`, `search_people`.
Status: `get_memory_status`.

Knowledge decisions use `decision` / `open_question`; decision changes use
`knowledge_event`. `search_knowledge` covers current knowledge, decisions and
open questions.

All are read-only. Missing or unshared data returns `not_found`; no sample
content is generated by the server.

## 7. Verification (2026-12-15)

- `cd bridge && npm test`: **29/29 passed** — pairing/auth/brute force,
  workspace validation, chat/SSE, job idempotency/restart/cancel/delete,
  timeout SIGKILL, split UTF-8, mirror disable/stale policy/expiry/re-enable,
  0/1/500/501/1,000/5,000-item sync, >2 MB/Japanese payload, over-limit
  rejection, idempotent/reversed/conflicting batches, restarts, incremental
  status/resume, expiry/cleanup, delta base/race/disable, MCP SDK registration.
- `python3 tools/checks/run-bridge-snapshot-checks.py`: **12 production
  snapshots** generated by `BridgeMemorySnapshot` (real privacy and
  `KnowledgeAccessPolicy`), synced through real SQLite sessions, and verified
  through actual MCP tool responses for required and forbidden items/strings.
  Covers summaries/transcripts/notes/Knowledge/tasks/documents/sources/people,
  folders+subfolders, sensitive exclusions, rejected Knowledge, documents-only
  and empty snapshots.
- `BridgeSharePolicyChecks`, `BridgeSyncPlannerChecks` (5,000-item batching,
  long Japanese, 1,200 deletions, stable digest, delta/tombstones/fallback), and
  `BridgeJobStoreChecks` (SQLite reopen/expiry) pass inside the full runner.
- Full regression runner: **exit 0, 345 PASS lines**. Debug and Release builds:
  **succeeded, 1 warning** (Xcode Widget Extension AppIntents metadata warning;
  zero source warnings). Native polish, UI copy (0 blockers/warnings) and
  responsive layout audits pass.
- Offline evaluation: 13 generation fixture cases / 0 failures; evaluation
  tests 29 passed + 18 subtests; native seven-way orchestration/SSE/SQLite mock
  passed with zero external API requests. Real-model comparison is Not Run.
- Sharing screen screenshots: `docs/native-polish/after/bridge-sharing-copy-375.png`,
  `-393.png`, `-440.png`, `-dark-375.png`, `-xxxl-375.png`; prior off-state
  screenshot remains.
- Legacy real-device checks from the prior pass (Bridge TLS pairing, iOS
  connection test `OK`, Codex/OpenCode harmless prompt and MCP read, summary
  save through normal pipeline) remain historical evidence from before this
  pass; they were not re-executed against a live Mac in this environment.

### 2026-12-15 job identity and cancellation pass

- `BridgeJobRunner` now includes an `operationID` in the request key. A retry
  of the same persisted summary job or the same Ask AI send resumes the same
  Bridge job; an explicit regeneration creates a new job. The ID is threaded
  through `MeetingSummaryInput`, `MeetingSummarizer`,
  `MeetingSummarizer+ParallelComposition`, `CloudAIService`,
  `AIEngineService`, and `MemoraModel+AI`.
- Background suspension keeps the job ID for foreground resume. Cancellation
  while the app is active deletes the remote job. Terminal results re-check
  authorization before being returned.
- Cancelled-job cleanup only runs against the current Bridge base URL, and a
  `not_found` delete drops the local record instead of retrying forever.
- Test evidence: `cd bridge && npm test` 29/29; full host quality suite
  12/12 suites, cloud-session checks, and Bridge snapshot checks pass. Live second-Mac
  pairing, offline reconnect, background suspension and restart polling remain
  **Not Run**; see `docs/native-polish/AI_SLOP_AUDIT_2026_12_15.md` for the final
  pass record.

## 8. Blockers and not-run items

- **Apple sign-in**: requires provisioned Sign in with Apple capability and an
  Apple ID; simulator/device run **Blocked**.
- **Google/e-mail/cloud account**: requires `MemoraGoogleClientID`, Firebase
  auth and account backend; **Blocked**. No placeholder accounts.
- **Claude Code**: `ANTHROPIC_API_KEY` absent; **Blocked** (OAuth not reused).
- **Real Bridge second-Mac / physical iPhone**: pairing, offline reconnect,
  background job resume and restart polling **Not Run**.
- **Real-model summary quality/performance**: no provider key/budget; **Blocked**
  for real-model comparison, latency, token, memory and 30/60/120-minute tests.
- **10,000/50,000 item benchmarks**: outside the 5,000-item product cap; **Not Run**.
- **VoiceOver, Reduce Motion, QR camera, physical-device interaction**: **Not Run**.
- **Feature-specific AI map**: existing mapping remains Ask AI, meeting summary
  and source summary; Knowledge/tasks/documents/presentations follow existing
  selection until separately mapped.
- **Write tools**: intentionally absent; MCP remains read-only.

## 9. Re-run

```sh
cd bridge && npm test
cd .. && bash tools/checks/run-next-generation-checks.sh
bitrig build -destination 'generic/platform=iOS Simulator'
bitrig build -configuration Release -destination 'generic/platform=iOS Simulator'
```

MCP/local setup is in `bridge/README.md`. Pairing, connection test and sharing
are under Settings › AIモデル › 外部AIエージェント › Memora Bridge.

## 10. Rollback

Do not reset shared branches or rewrite history. Use `git revert` on `main` for
a committed change, or restore individual files from the existing read-only
tags (`backup/pre-security-memory-reliability` → `9232498f`,
`backup/pre-native-polish-2026-12-14` → `d56da350`). No new branch is needed.
Original pre-bridge tag remains `backup/pre-external-ai-2026-12-14` → `63596b41`.

## 11. Screenshots

- `docs/figma-work/after/bridge-settings-375.png` — paired Bridge over pinned TLS.
- `docs/figma-work/after/bridge-agents-375.png` — Codex available, Claude blocked with reason, OpenCode available.
- `docs/figma-work/after/bridge-model-registered-375.png` — registered Bridge model.
- `docs/figma-work/after/bridge-share-375.png` — explicit sharing controls.
- `docs/figma-work/after/bridge-connection-test-375.png` — real `OK` connection test.
- `docs/figma-work/after/bridge-ai-model-status-375.png` — registered Bridge
  model shows `利用できます` instead of a false `APIキー未設定`.
- `docs/native-polish/after/bridge-sharing-off-375.png` — sharing off shows
  「削除待ち」 and the offline/logical-deletion caveat.
- `docs/native-polish/after/bridge-sharing-copy-{375,393,440,dark-375,xxxl-375}.png`
  — latest sharing copy verification at 375/393/440, Dark and AX XXXL.
- `docs/figma-work/after/auth-apple-blocked-375.png` — honest Apple capability failure, no account created.

### 2026-12-15 cancellation lifecycle and legacy recovery

- `BridgeCancelReason` now carries explicit caller intent through
  `BridgeCancellationRegistry` (operation-ID keyed, bounded, expiring):
  `userCancelled`, `backgroundSuspended`, `contextRevoked`, `superseded`,
  `appTerminated`, `timeout`, `transportFailure`. `BridgeJobRunner` no longer
  infers cancellation from UIApplication state. Explicit stops, revocation,
  supersession and timeout delete remote work; background/app interruption keeps
  the remote job ID and records a suspended state for a foreground resume.
- `BridgeJobState` defines queued/running/suspended/reconnecting/completed/
  failed/cancelRequested/cancelled/expired with guarded transitions.
  `BridgeJobLifecycle` rejects terminal-to-running and other invalid moves
  without mutating the record. `BridgeJobRecord` stores schema version 2,
  operation ID and cancel reason; `BridgeJobStore.reconcileAfterRelaunch()`
  marks in-flight v2 work suspended with the inferred `appTerminated` reason
  once per new app process.
- Source summaries persist `summaryOperationID` and
  `summaryOperationConfiguration` on `ProjectSource`. A manual retry after
  process interruption resumes the same Bridge job only when source reference,
  template, model and base URL still match; terminal outcomes clear the fields.
  Meeting summaries use the persisted pending job ID; Ask AI uses its per-send
  request ID. Parallel parts share the logical operation identity while their
  request key still includes each step's prompt content.
- Legacy records written under the old v1 request key (`schemaVersion == nil`)
  are detected by base URL and cleaned once instead of being orphaned by v2
  keys. Cancel-requested and timeout-expired records share the same base-URL
  cleanup; `not_found` deletes drop the local entry, while terminal legacy
  records are removed locally.
- Host evidence: `BridgeJobLifecycleChecks` (all 9 states, transitions, terminal
  lock, cancel policy, registry, legacy/cleanup predicates),
  `BridgeJobStoreChecks` (SQLite reopen, relaunch suspension, legacy boundary,
  terminal expiry), updated `run-bridge-snapshot-checks.py`; full regression and
  live second-Mac/physical-device validation are recorded in
  `docs/PRODUCT_QUALITY_REFINEMENT.md`. Live Mac/iPhone pairing, background job
  resume and server restart remain **Not Run** here.
