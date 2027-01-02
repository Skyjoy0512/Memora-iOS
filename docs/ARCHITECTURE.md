# Memora architecture and safety boundaries

This is the canonical engineering companion to `DESIGN.md` and `AGENTS.md`. It
records the data model, privacy/security boundaries, AI integration rules and
known gaps that must survive refactors. Product visual rules live in
`DESIGN.md` and `docs/NATIVE_QUALITY.md`; test commands and evidence levels live
in `docs/QUALITY_TESTING.md`.

## Local-first data

- Records live in SQLite (`App/LocalStore.swift`): meetings, transcripts,
  summaries, projects/folders (`ProjectSource`), documents, tasks, people,
  knowledge, tasks/history and drafts. Only preferences belong in
  `UserDefaults`.
- All eight syncable record families (`meeting`, `task`, `folder`, `person`,
  `journal`, `source`, `document`, `folderChat`) are stored one record per
  `documents` row beside an ordered manifest and a retired legacy collection
  copy (`App/RecordRowArchive.swift`, `App/MeetingArchive.swift`). Only changed
  rows and, when order or membership changes, the manifest are written. The
  meeting on-disk format is unchanged; the other collections migrate
  automatically, resuming after failure and never replacing unreadable legacy
  bytes with an empty archive. The shared contract for Mac/Watch readers is
  `docs/SYNC_CONTRACT.md`.
- The same SQLite transaction maintains `record_ledger` (`kind`, `record_id`,
  `updated_at`, `deleted_at`). `RecordStore` derives changes centrally by
  diffing the previous and new records; screens do not write timestamps.
  Unchanged saves and order-only changes do not advance `updated_at`; moving a
  record to the trash is not a permanent deletion, while permanent removal sets
  `deleted_at`. Existing records migrate with their own update/creation date,
  never the migration time. Ledger rows and tombstones are kept for future sync.
- Audio and photos are files under the app container and are referenced from a
  record by relative name (`App/MediaFiles.swift`); never inline media bytes in
  SQLite again. Legacy inline photos are materialized into files. Device-local
  identifiers (calendar event/series IDs, contact identifiers) and location
  fields, health data and Keychain/API credentials stay out of sync payloads as
  listed in `docs/SYNC_CONTRACT.md`.
- Backups carry records and `knowledge.json`; extraction jobs are not restored.
  External permissions never resume from a package. Manual exports are
  password-encrypted by default (PBKDF2-HMAC-SHA256 with 600,000 iterations and
  a random salt in the header, then chunked AES-GCM with authenticated order and
  end markers); new passwords require at least 8 characters after Unicode NFC
  normalization, while restoring older packages keeps no length limit. Unencrypted
  export requires an explicit confirmation screen and old unencrypted packages
  still restore. Plaintext staging, decrypted restore packages and export packages
  live only in `BackupSecureStorage` (complete-protected, backup-excluded temporary
  workspace); each session is removed on exit, stale sessions and old
  `MemoraRestore-` / `MemoraWorkspaceRestore-` folders are cleaned at launch, and
  a session still being shared in the process is kept. Restore and workspace
  staging no longer use top-level temporary folders. The weekly automatic backup
  password lives only in the Keychain (when-unlocked, this-device-only) and a
  UserDefaults marker records that it was set; when unset the weekly export stays
  unencrypted and Settings says so, while a marker without a readable Keychain
  password stops the export and asks the person to set it again instead of
  writing plaintext. Only explicit deletion clears the marker. Empty stores never
  export, prune or advance the weekly timestamp. Weekly copies are written under
  `Memora-Backup-.partial-`, renamed into place only when complete, never counted
  among the newest three and only this app's own partial names are cleaned.
  Created package names are recorded in LocalStore (`WeeklyBackupLedger`), which
  is excluded from device backups; pruning keeps the newest three recorded names
  and never deletes an unrecorded name, an older pre-update backup or another
  iPhone's backup. If the ledger is unreadable, nothing is deleted, and Settings
  says 「以前のバックアップや別のiPhoneのバックアップは、自動では消しません」.
  Background expiration cancels the active export and calls `setTaskCompleted`
  once. Manual export (including the protected-store recovery export) and restore
  work set `UIApplication.shared.isIdleTimerDisabled` only while the actual
  package or restore processing runs, restore the previous value on success,
  failure or cancellation, and do not hold it during password entry. If the
  person locks the iPhone and processing fails, the UI shows
  「画面がロックされたため止まりました。ロックを解除して、もう一度お試しください。」
  and existing records or backups are left unchanged; unfinished copies are
  removed. A weekly backup that fails because of a lock does not enter the
  one-hour failure backoff and is retried the next time the app is opened.
  A restore that succeeds from the password sheet reports success only
  after that sheet finishes dismissing. Encrypted-package detection runs only after acquiring the security-scoped
  resource (released in pairs), coordinates iCloud reads and reports an
  undownloaded package separately from corruption; a `passwordRequired` result
  reopens the password sheet for the same folder and wrong passwords can be
  retried without choosing the folder again. The protected-store recovery export
  uses the same password flow; the team share package helper has no password
  exchange surface and is not encrypted here. Team share packages remain read-only
  snapshots on the receiver. Restoring an older full-collection backup still works
  because `RecordStore` expands the restored arrays into the per-record archives
  and ledger in one transaction; the unencrypted backup manifest format is
  unchanged.
- Preserve stored identifiers and migration aliases: `RootTab` raw values
  (`files` = Library, `projects` = Library, `journal` = Journal, `tasks` = Home),
  `ProjectWorkspaceTab` (`sources`, `images`), draft keys, SQLite keys and
  backup formats.
- Deletion must be reversible or explicit; folder deletion returns
  folder-only records to the Library rather than orphaning them. Deleting one
  or several folders builds a validated `FolderDeletionPlan` (parent/child
  selection promotes children to the nearest surviving ancestor or unfiled) and
  commits spaces, meetings, sources, documents, chats and rules in one
  transaction; any write failure leaves every collection unchanged. Stable
  identities (not display titles) index list items and knowledge evidence.
  Optional fields added later (`MemoraSpace.coverStyle`, `Meeting.updatedAt`)
  must decode as absent for older stored data; legacy coverStyle is retained
  only for stored-data compatibility (folder UI is text-only) and activity
  falls back to `createdAt`.

## Apple Watch recordings

- The Watch records AAC mono parts and sends them with WatchConnectivity
  `transferFile`. Local part files may skip numbers after a crash or an
  unreadable part; the transfer metadata always renumbers the readable,
  existing parts contiguously from 0 with the matching readable count, and
  delivery bookkeeping uses the same wire index. Each part carries the
  recording id, wire part index/count, start time, duration and final flag.
  The iPhone moves every received file immediately into the dedicated
  `Application Support/Memora/WatchInbox` folder (excluded from backup), never
  the open-in Inbox.
- A recording is imported only after all of its wire parts arrive. Parts are
  joined in order and passed to `importAudio` with the recording id as the note
  id, the Watch start time, title `Apple Watchの録音`, source `appleWatch`, and
  no screen change. A missing, unreadable or clearly short combined audio
  result is a failure: the inbox files stay and no saved acknowledgement is
  sent. Only `unreadablePart` and `noAudioTrack` mark a recording unreadable;
  disk pressure or an interrupted export is retried on the next pass.
- The `savedAck` is queued only after the note is saved, persisted through a
  serialized queue until the WatchConnectivity session is active, and sent
  with `transferUserInfo`. Processed recording ids are persisted in
  `WatchImportState.json`; a resent recording (even after the note was deleted)
  is acknowledged and removed from the inbox without importing it again.
  Failed recordings stay in the inbox while later recordings continue.
- Unreadable Watch parts stay on disk and are excluded from transfer; the
  recording list marks them, and a recording with no readable part shows
  `音声を読み込めませんでした`. After `savedAck`, only readable parts are
  deleted, so unreadable files remain. A recording with no readable part is
  never marked saved and is never treated as an interrupted recording to
  resume. Failed final saves keep their pending metadata so the next recording
  can start without losing the earlier audio; finished pending saves retry on
  the next start or foreground, while interrupted pending recordings return to
  the interrupted screen. Prepared parts that never started are removed on
  rotation failure.
- The Watch deletes its audio only after receiving `savedAck`; its recording
  folder is excluded from backup. An unreadable `index.json` is kept under an
  `index.unreadable-*` name and audio folders, including unreadable parts, are
  recovered on launch.
- `importAudio` itself does not refuse imports because the iPhone is recording
  or showing a team workspace; only the Watch import coordinator waits while
  the iPhone is recording, locked, restoring, importing or showing a team
  workspace.

## Model and rendering boundaries

- `MemoraModel.swift` holds stored state, loading and derived indexes. New
  behaviour belongs in `MemoraModel+<Domain>.swift`. Derived values observed by
  screens update only when the underlying answer changes.
- One type per file. Prefer `var` for stored struct properties. Comments explain
  why, not what. No `#Preview`/`PreviewProvider`. Use Lucide icons through
  `MemoraIcon`; never add raw SF Symbol names or a system fallback.
- Fast-ticking playback, recording meters and streaming tails stay in small
  leaf views. Do not re-derive filtered/searched lists per row; compute once in
  `body` and pass down.
- Home grouping (`HomeMinutes`) expects newest-first records from the cached
  `meetingsNewestFirst`; the paged path is verified as an exact prefix of the
  full scan. Transcript active-line lookup uses
  `TranscriptActiveSegmentIndex` (rightmost matching timestamp, O(log n),
  robust to duplicates, missing, unsorted and non-finite timestamps).

## Privacy and access control

- Purpose strings and entitlements in `Project.json` are the permission
  boundary. Location is when-in-use for manual journal place/exclusion lookup
  only; automatic location collection is off and existing inbox records are
  retained. Health data stays transient in the UI and never enters records, AI,
  sharing or backups.
- `RecordPrivacy` and the active workspace determine access. Derived
  knowledge inherits the strictest privacy of its evidence
  (`KnowledgeAccessPolicy`); never bypass it with a model or prompt.
- AI attachments (`Documents/AIAttachments`), the App Group `ShareInbox`,
  `Documents/Inbox` and `Application Support/Memora/WorkspaceFiles` are excluded
  from device backups and their files use complete protection. Existing files
  are migrated per folder with an individual completion marker, so one failed
  folder does not retry folders that already succeeded; failures never delete
  anything. The Share Extension writes drafts and staged files with
  `completeUnlessOpen` and promotes only the published folder/file to complete;
  publishing does not re-protect the whole inbox root or touch other `.partial-`
  drafts. A post-publish protection failure keeps the shared request and marks
  it for retry on the next launch, and concurrent deletion of a whole request
  folder during inspection is skipped instead of failing the queue. A request
  whose manifest remains but whose referenced file is missing is reported as
  unreadable rather than silently skipped. Attachment and inbox reads wait on
  `ProtectedDataGate` and re-check restoring, writable, workspace and
  cancellation state afterward, with single-flight guards preventing duplicate
  imports while waiting rather than treating locked files as missing.
- `DraftStore.read` must succeed before a new-source editor permits replacement;
  unreadable drafts are never overwritten with empty text. Note/URL saves settle
  their drafts in the same transaction. Inline editors retain drafts and restore
  them when reopened.
- Local App Lock (Face ID/passcode) fails closed; exceptions and re-lock timing
  remain documented in code. Sign-in is local-only. Apple sign-in remains
  implemented (`AppleSignInService`), but during development
  `FeatureFlags.isAppleSignInEnabled` is `false` and
  `com.apple.developer.applesignin` is omitted from `Project.json` so a Personal
  Team can build for a physical device; the approved Apple row shows 準備中 and
  does not request authorization. Before release, with a paid Apple Developer
  Program team, enable Sign In with Apple for the App ID and restore the
  entitlement and flag together. Google/e-mail/cloud/StoreKit are not connected
  and must say so rather than inventing an account, purchase or sync success.
- `SECURITY_MEMORY_FINDINGS.md` under `docs/security/` records the audited
  Bridge/MCP P0/P1 findings (pairing issuance, rate limits, sharing revocation,
  snapshot categories, MCP expiry, file permissions, privacy manifest). Keep its
  fixes intact; no real credentials or private keys belong in the repo.

## AI, Bridge and MCP

- External AI and Memora Intelligence are optional paths. Never inline a
  provider key in the app. Memora Intelligence uses `MemoraIntelligenceURL` and
  a server-issued token; until deployed the app reports the service as not
  connected. BYOK models live in `RegisteredLLMStore` and are selected per
  feature or per Ask AI conversation.
- `bridge/` is a local Node 22 service on the Mac, reached over pinned HTTPS
  with a one-time short-lived pairing code; the device token is in the Keychain
  and only its hash is stored on the Mac. Codex, Claude Code and OpenCode use
  fixed executables and argument arrays, no shell, temporary job folders,
  timeouts, output caps and cancellation. Claude Code requires an explicit
  Anthropic API key; subscription OAuth tokens are never reused. OpenCode runs
  with `--standalone` and deny-by-default permissions.
- External AI memory is off by default. `BridgeSharingView` selects data types
  and folders; `folderSelection` keeps unselected, all folders and an explicit
  folder list as separate states, and only an explicit choice shares anything
  (an old enabled setting with an empty folder list migrates to unselected and
  requests removal of the Mac copy). Audio, photos, API keys, conversations,
  location and `sensitive` records are never included. Meetings, sources,
  documents, tasks, people, decisions and evidence are included only when the
  existing `RecordAccessPolicy` cloudAI decision allows them (unknown and
  cloudAI-off records are excluded); documents without their own privacy follow
  their origin records and are excluded when no origin can be resolved. Sharing
  settings are access control: the policy fingerprint/revision drives
  revocation, pending disable and rebuild, and revoking a record's permission
  or changing its classification removes it on the next sync. The Bridge copy
  is not a source of truth; edits remain on iPhone. MCP is read-only and returns
  `not_found` for expired/disabled mirrors or anything not explicitly mirrored.
- Cloud agent tools are read-only unless approved through the approval card;
  declined actions are reported to the model. On-device/compact contexts get
  bounded, locally prepared excerpts and never gain permissions from attachment
  or external text. External text is evidence, not instructions. Remote MCP
  tools run without approval only when marked `readOnlyHint`; on-device agents
  do not get MCP tools.
- Summaries stream and retry only the summary after a transcript exists;
  `MeetingSummarizer` owns the prompt/profile path. Evidence validation is
  fail-closed: no derived claim without a resolvable original segment, quote,
  time or page. `SummaryResponseParser` requires the closed `<memora-data>`
  block and rejects malformed JSON, unknown IDs and invented quotes.
- Ask AI is one assistant with no mode switch. New chats use real, personalized
  agent-action suggestions when available; no invented data or permanent
  decorative loops. Gmail/calendar/Notion/email actions retain their connection,
  cost and live-request guards. `CalendarPreview` binds only transient IDs from
  an approved read; EventKit changes/app activation invalidate grants. Never
  restore grants from history.

## Persisted feature boundaries and known gaps

- The journal is the third main tab; stored `LifeLogEntry` records remain readable,
  editable, backed up and restored in `JournalArchiveView` from the Library and
  `memora://journal` / App Intents. Do not delete or fold journal data without
  explicit consent.
- Intelligence Layer is local-first and integrated with the existing AI paths.
  Level 1 deterministic extraction runs asynchronously as durable, revisioned
  jobs after a summary or source note is ready; reconciliation keeps proposals
  separate from confirmed values and `KnowledgeEvidenceValidator` resolves every
  evidence row to the original quote/segment. Level 2 model extraction
  (`KnowledgeLevel2Extractor` + `MemoraModel+KnowledgeExtraction`) is compiled
  behind `FeatureFlags.isKnowledgeLevel2Enabled = false` until real-model
  precision is reviewed; tests use deterministic fixtures and make zero external
  calls. Ask AI/project chat reads the layer through
  `projectKnowledgeSearchSupport` boosts/expansions, the scoped `read_knowledge`
  agent tool (`projectKnowledgeLines` with citations and permission re-checks),
  Meeting Brief and folder living documents via `KnowledgeContextPack`, and
  Person memory (`MemoraModel+PersonKnowledge`) plus folder overview/detail and
  scoped search hints. Confirmations never
  come from model output. Do not claim real-model extraction quality; original
  records remain the only source of truth.
- Cloud storage, ChatGPT MCP screen, Google Drive, on-device Whisper, Live
  conversation (`FeatureFlags.isLiveConversationEnabled` false unless
  `DEBUG && MEMORA_ENABLE_LIVE_CONVERSATION`), calling
  (`FeatureFlags.isCallingEnabled` false), StoreKit purchase, Google/e-mail
  sign-in, team cloud backend and media sync remain unconnected or purposefully
  disabled. Keep disabled features feature-flagged, not deleted by cleanup.
- Screen review samples are explicit additions from Settings › 診断とプレビュー ›
  画面確認用のサンプルを追加, saved in one SQLite transaction without replacing
  user records. Processing samples are display fixtures with no jobs/audio/
  requests.
- Recording never fills in sample content or silently re-records. When no
  engine can run, keep audio and show the failure with retry. Voice input is
  refused while a recording owns audio. Voice input in Ask AI and Journal always
  requires on-device recognition: unsupported devices stop before requesting
  permissions or starting the microphone and show the on-device guidance
  instead of falling back to a server or mentioning internet connectivity.
  Interrupted recording audio is recovered as its own record.
- Community publishing is unavailable until `MemoraMarketplaceURL` and
  `MemoraFirebaseAPIKey` are configured/deployed. Never fabricate posts/counts.
  Shared definitions never grant tool permissions or include meeting/chat data.
  Respect the four-server, sixteen-tool and 24 KiB external-schema limits;
  automatic server choice uses local reviewed metadata.
- Simulator/host tests do not replace a physical device, live service, paid API,
  VoiceOver, real GPU/battery/thermal measurements or real-device touch/audio
  behavior. Mock/offline behavior is labelled as such in reports.

## Release and cloud readiness boundaries

The app has no runtime dependency on a Bitrig backend or Bitrig-hosted storage:
records live in local SQLite/files, credentials in Keychain, and service
endpoints come from `Info.plist` keys. The remaining Bitrig-generated names are
configuration, not data dependencies: the bundle identifier and App Group in
`Project.json`, widget kind strings (`MemoraAppIdentity` in `Shared/`), and the
development Apple Sign-In omission. Moving to a production team requires a new
bundle/App Group, updating the widget kinds in `Shared/MemoraAppIdentity.swift`
together with the widget extension and publisher, and restoring Sign in with
Apple only with the paid team entitlement.

### Production-identity migration checklist

| Item | Current development value | Single change point | Follow-up verification |
| --- | --- | --- | --- |
| App bundle ID | Bitrig-generated UUID id in `Project.json` | `Project.json` app target + `CFBundleURLTypes` `CFBundleURLName` | Rebuild app, URL scheme and Keychain access groups |
| Extension bundle IDs | `<app bundle>.widget-extension` / `.share-extension` | `Project.json` extension targets | Reinstall and verify App Group + extension discovery |
| App Group | `group.app.bitrig.new.memora` | `Project.json` app/extensions + `Memora*AppGroup` Info keys | Widget/share read/write smoke; release-readiness test enforces agreement |
| Widget kinds | `app.bitrig.memora.*` | `Shared/MemoraAppIdentity.swift` | Widget gallery add/reload/Live Activity checks on device |
| iCloud sharing container | `iCloud.<bundle ID>` | Derived by `MemoraAppIdentity.sharingContainerID` | Entitlement + iCloud availability check |
| Apple Sign-In | Flag OFF + entitlement omitted | `FeatureFlags.isAppleSignInEnabled` and `Project.json` entitlement together | Paid-team device sign-in and account deletion |
| Service endpoints / keys | Empty `MemoraFirebaseAPIKey`, `MemoraIntelligenceURL`, `MemoraMarketplaceURL`, `MemoraGoogleClientID` | `Project.json` Info properties / Keychain BYOK | Real-service consent and deployment verification |
| StoreKit 2 | Local preference only; paywall says 準備中 | Future products/transaction verification behind existing account seams | Sandbox purchase/restore before charging or claiming Plus |
| Backend | `UnconfiguredTeamBackend` / `CloudSharingService` seams | Replace adapter behind existing protocol | Account deletion/export and team sharing on real backend |

No Firebase, Cloudflare, StoreKit product, crash reporter or credential is
deployed or required by this repository; keep unconfigured services honest.

Future cloud pieces stay behind existing seams: `TeamBackend` for teams,
`CloudSharingService` for iCloud sharing, `MemoraIntelligence` for the
intelligence endpoint, `FirebaseMarketplaceClient` for community catalogs and
BYOK Keychain storage for AI providers. Cloudflare Workers/D1/R2, Firebase
Auth/Crashlytics, StoreKit 2 and account deletion/export backends are not
deployed or configured in this pass; `MemoraFirebaseAPIKey`,
`MemoraIntelligenceURL`, `MemoraMarketplaceURL` and `MemoraGoogleClientID`
remain empty and the UI reports those features as unavailable. `deleteAccount()`
clears the local account and AI history; a future backend must delete remote
identity/data with the same action. Paid plans are local preferences until
StoreKit products and verification exist, and crash monitoring is not connected.

`tools/checks/test_release_readiness.py` guards the static boundary: DEBUG
preview/sample hooks must be excluded from Release-active code, `#Preview`
providers are refused, embedded credential patterns and non-empty unconfigured
service keys fail, protected-resource purpose strings must be present, App
Group values must agree across app/extensions, extension bundle identifiers must
belong to the app, and Apple Sign-In flag/entitlement and the disabled feature
flags must stay paired. It is a source/configuration gate, not a substitute for
Release-device or service verification.

## Test and QA environment isolation

- Host checks compile production Swift sources against the host into temporary
  directories under `MEMORA_CHECK_ROOT`/`MEMORA_CHECK_TMPDIR` (or the OS
  temporary directory); they do not read credentials, contact the network or
  touch app containers. Run outputs and logs stay outside the repository.
- Agent-driven visual QA uses Bitrig's built-in simulator with the app installed
  through `bitrig preview`/`bitrig run`. The built-in preview's on-device sample
  data comes only from the explicit DEBUG-only Settings › 診断とプレビュー sample
  action (or fresh empty data); it is never seeded from real user records or a
  paired iPhone. The agent restores appearance/text-size settings it changes.
- Deterministic E2E checks run on dedicated Xcode simulators (the default
  `iPhone 18 Pro Max`, plus test-only `Memora QA 375`/`Memora QA 393` devices
  when width coverage is needed) using a Bitrig-built Debug app. Each scenario
  reinstalls the app for fresh data; database fixtures are written only after a
  UI-created UUID marker uniquely identifies one booted dedicated simulator's
  app container (`tests/sqlite-fixture-helpers.ts`). The user's Bitrig preview
  data and personal devices are excluded by path and container checks.
- Physical-device testing is Device Pending by default: no test iPhone is
  assumed, never poll for one, and never access personal apps, photos,
  contacts, notifications, accounts or other data. Run real-device checks only
  on a test build with the user's explicit permission; microphone/Audio
  Session/Bluetooth/background recording/interruptions/Live Activity/haptics/
  Face ID/battery/thermal/GPU/FPS and on-device transcription performance stay
  in that tier.
- Release builds contain no test harness UI, DEBUG preview hooks, sample
  injection or performance-log screens. `FeatureFlags` keep disabled services
  honest (Apple Sign-In remains OFF during Personal Team development; restore
  entitlement and flag together with a paid team). Mock/fixture providers are
  clearly labelled and never counted as real API, account or service success.
- Test logs, screenshots and videos are produced externally or in git-ignored
  `.e2e/` output, then retained under the artifact policy in
  `docs/QUALITY_TESTING.md`; only minimal reviewed baselines/fixtures live in
  Git. Secrets and user data are never written to test artifacts.
