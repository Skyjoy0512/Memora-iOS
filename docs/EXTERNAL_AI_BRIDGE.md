# Memora — External AI agents and MCP

Date: 2026-12-14. Base: `63596b41`. Recovery tag:
`backup/pre-external-ai-2026-12-14`.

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
| Bridge HTTPS server, pairing, device tokens | **Passed** (Node tests + iOS pairing over pinned TLS) |
| Bridge OpenAI-compatible chat | **Passed** (Node tests; iOS connection test returned `OK`) |
| Bridge jobs / idempotency / cancellation | **Passed** (Node tests; iOS background job client not built) |
| Codex adapter | **Passed** (harmless `OK` prompt; usage returned) |
| OpenCode adapter | **Passed** (harmless `OK` prompt; 38 models detected) |
| Claude Code adapter | **Blocked** (requires `ANTHROPIC_API_KEY`; OAuth not reused) |
| iOS registered Bridge model | **Passed** for Ask AI, summary generation, record save, tasks and Knowledge |
| Feature-specific AI map | **Partial/Passed for Ask AI and source-summary selection**; no separate rows for Knowledge/tasks/documents/presentations |
| Memory sharing settings + snapshot | **Passed with debug sample fixture** |
| MCP STDIO server, 18 read-only tools | **Passed** (protocol test; Codex client E2E) |
| Codex → Memora MCP | **Passed** (read `06 要約済み（サンプル）`) |
| OpenCode → Memora MCP | **Passed** (called `search_records`, answered the title) |
| Claude → Memora MCP | **Not Run** (no API key) |
| QR scanner | **Implemented; Not Run** (camera not exercised) |
| Streamable HTTP MCP / Bonjour / Windows / Linux | **Not implemented / Not Run** |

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

- One-time 8-digit pairing code, five-minute expiry, hashed at rest.
- Device tokens in Keychain; only SHA-256 hashes on the Mac.
- Self-signed TLS certificate generated locally; pin is shown once and fixed
  in `BridgeTrustStore`/`CloudHTTPTransport` for every Bridge call.
- No shell; fixed executable names and argument arrays. iOS cannot send a
  command, path, environment variable or arbitrary CLI flag.
- Codex: temporary empty `CODEX_HOME` with only `auth.json` linked, read-only
  sandbox, ephemeral session, no user rules, temporary cwd.
- Claude: `--bare`, no tools, no session persistence, explicit API key only.
- OpenCode: `--standalone`, temporary cwd, deny permissions overlay.
- Job/device/workspace isolation, idempotency, timeout, cancellation and output
  caps. No unauthenticated HTTP MCP; no public port guidance.

## 6. MCP tools

Records: `search_records`, `get_record`, `get_transcript`, `get_summary`,
`get_record_evidence`.
Projects/Knowledge: `list_projects`, `get_project_context`,
`search_knowledge`, `get_decisions`, `get_open_questions`, `get_tasks`,
`get_decision_history`.
Documents/Sources: `search_documents`, `get_document`, `search_sources`,
`get_source`, `search_people`.
Status: `get_memory_status`.

All are read-only. Missing or unshared data returns `not_found`; no sample
content is generated by the server.

## 7. Verification

- `bridge/npm test`: **5/5 passed** (pairing/reuse/auth, chat/SSE, jobs/
  idempotency/device isolation, mirror search/delete, MCP SDK registration).
- Codex adapter: **passed** with a harmless `OK` prompt; real token usage
  returned.
- OpenCode adapter: **passed** with a harmless `OK` prompt.
- Bridge TLS + iOS pairing: **passed**; certificate fingerprint pinned.
- Bridge connection test from iOS: **passed** (`接続テストに成功しました（OK）`).
- Memory snapshot with the debug sample fixture: **15 items** mirrored
  (8 records, 5 transcripts, 1 summary, 1 project).
- MCP protocol test: 18 tools listed; `get_memory_status` and
  `search_records` returned the synced sample; summary returned 541 characters.
- App-layer Ask AI through Bridge: **passed**; feature setting resolved to
  `cloud / codex`, the bridge returned `OK`.
- Summary through Bridge: **passed** after making the existing parser accept
  both contract strings and object-form `decisions`/`openQuestions` returned
  by external agents. The source ID and quote still pass the existing source
  validator; malformed JSON is still refused.
- Summary save through the normal `generateSummary` pipeline: **passed** on a
  sample record — saved summary length 262, 1 decision, 1 task ("初回録音フロー
  を固める"), and 7 Knowledge items. The task is present in the persisted
  `memoraTasks` SQLite document, and the Knowledge rows are under the
  `memoraKnowledge.v1.*` documents with the source meeting ID.
- Codex as MCP client: **passed**; called `search_records` and answered
  `06 要約済み（サンプル）`.
- OpenCode as MCP client: **passed**; called `memora.search_records` and
  answered `06 要約済み（サンプル）`.
- iOS Debug/Release build: **passed** (13 existing warnings) at the last full
  build; final build is rerun before commit.
- Full host regression suite: **170 passed / 0 failed** on the last run,
  plus the Bridge 5/5 suite.

## 8. Blockers and not-run items

- **Apple sign-in**: requires a provisioned Sign in with Apple capability and
  an Apple ID. The simulator has neither; error 1000 is reported honestly.
- **Google/e-mail/cloud account**: requires `MemoraGoogleClientID` and a
  deployed account backend. No credentials are present.
- **Claude Code**: `ANTHROPIC_API_KEY` is not set. Subscription OAuth is not
  reused by policy.
- **Feature-by-feature AI map**: `FeatureAIModelStore` covers meeting summary,
  Ask AI and source summary. Knowledge/tasks/documents/presentations still
  follow the existing Ask AI/summary configuration; there is no separate row
  for each of those yet.
- **Ask AI/summary through the visible UI**: the app-layer Ask AI, summary
  generation and normal record-save pipeline passed through a debug trigger.
  The visible composer tap test was not completed because simulator
  coordinates were unreliable.
- **MCP clients**: Codex E2E passed; OpenCode/Claude MCP registration was not
  run. Streamable HTTP MCP and OAuth are not implemented.
- **QR scanner**: implementation exists; camera scan was not exercised.
- **Bonjour, Windows, Linux, Tailscale automation**: not implemented/not run.
- **External agent quality/cost comparison**: not run with real meeting data;
  actual prompt tests were harmless fixtures only.
- **Write tools**: intentionally absent.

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

`git reset --hard backup/pre-external-ai-2026-12-14` returns to `63596b41`.

## 11. Screenshots

- `docs/figma-work/after/bridge-settings-375.png` — paired Bridge over pinned TLS.
- `docs/figma-work/after/bridge-agents-375.png` — Codex available, Claude blocked with reason, OpenCode available.
- `docs/figma-work/after/bridge-model-registered-375.png` — registered Bridge model.
- `docs/figma-work/after/bridge-share-375.png` — explicit sharing controls.
- `docs/figma-work/after/bridge-connection-test-375.png` — real `OK` connection test.
- `docs/figma-work/after/bridge-ai-model-status-375.png` — registered Bridge
  model shows `利用できます` instead of a false `APIキー未設定`.
- `docs/figma-work/after/auth-apple-blocked-375.png` — honest Apple capability failure, no account created.
