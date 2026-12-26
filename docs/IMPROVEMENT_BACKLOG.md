# Memora — open improvements and deliberate deferrals

Updated 2026-12-23. Historical daily progress was removed from the working tree
and remains in Git history. This file records only current open items, deliberate
deferrals and pointers to the canonical decision documents.

## Current implementation status

- Product quality refinement and B — Flow intelligence motion are enabled and
  verified on the host/simulator evidence recorded in `docs/native-polish/`.
- Native Quality standard is now consolidated in `docs/NATIVE_QUALITY.md`.
  Architectural/security boundaries are in `docs/ARCHITECTURE.md`.
- Autonomous QA environment (2026-12-19): Bitrig Simulator Use operates the
  built-in simulator (AX tree, touch/drag/scroll/type, screenshots/recording,
  appearance/text/accessibility settings, run logs); the existing `tests/` E2E
  runner works on a dedicated Xcode simulator with a Bitrig-built app after the
  CoreSimulator version match was restored; `tools/checks/run-qa-mode.py` and
  `tools/checks/visual_regression.py` provide Quick/Standard/Full planning,
  evidence output and reviewed-baseline screenshot comparison. Details and
  limits are in `docs/QUALITY_TESTING.md`.
- Ask AI 2.0, adaptive structured summaries, workspace/project photos with OCR,
  recording recovery/originals, on-device transcription, Gmail/Notion read/export,
  calendar preview, resident agents, Marketplace discovery, Bridge/MCP hardening
  and security findings fixes are implemented as described in their domain docs
  and `docs/ARCHITECTURE.md`. They are not claims of real-account or device
  verification.
- Project folder Library (2026-12-20, reliability pass): the root browser
  defaults to a responsive two-column grid (one column at accessibility sizes,
  up to six columns on wide containers) with a persisted grid/list switch,
  pinned-first sorting by updated/created/name or manual order in either
  direction, and manual up/down reordering kept separate for pinned and
  ordinary folders while the stored sort survives automatic sorts. Counts and
  latest content dates come from one cached summary pass including descendant
  activity; viewing, progress ticks and restarts do not change content dates,
  while renames and content edits do. Multi-folder batch delete is planned and
  committed in a single SQLite transaction: files move to the nearest surviving
  ancestor (or unfiled when a root folder is deleted) and any failure leaves
  every record and folder unchanged. Mixed record/document/source moves and
  removals use one validated `FolderFilingPlan` transaction, and folder
  deletion keeps recording/auto-filing/recent/chat state consistent (including
  the recording draft in that transaction). Folder cards, rows, favorites,
  subfolder rows and the workspace header lead with a monochrome template symbol
  from `MemoraSpace.symbol` (18 built-in symbols with `folder.folder` fallback);
  no per-folder colour or monochrome cover image/cover editor is shown, and the
  legacy `coverStyle` field only decodes older documents. The workspace opens on
  概要 with the 概要・ファイル・チャット・成果物 switcher pinned; the folder
  header scrolls away and the 概要 lists next meeting, up to three tasks, open
  questions, current decisions and recent files from cached on-device data
  without AI calls. Empty folder chat offers up to
  three prompts derived only from that folder's deduplicated AI evidence scope
  (unresolved questions, overdue tasks, changed meetings, decisions, sources;
  none for an empty folder). Choosing one stages text in the composer and only
  the first send creates a conversation. Transient progress updates keep the
  folder summary/candidate caches; `FolderScaleChecks` covers normal/heavy/
  stress datasets on host CPU.
  Grid/list and sort preferences live in UserDefaults keys
  `memora.library.folderDisplayMode`, `memora.library.folderSortField` and
  `memora.library.folderSortAscending`. Implementation is verified on
  simulator/host fixtures; see `docs/native-polish/design-review.md` and
  `docs/QUALITY_TESTING.md`.

## Deliberate deferrals

- **Journal**: the tab shows days, weeks and months from data that already
  exists. Health review, automatic location collection and all-day Omi
  recording stay off.
- **Free allowance for Web検索 / くわしく調べる**: needs a server that counts and
  pays for the calls. Until then the app shows 「準備中」 and uses the person's key.
- **Live voice conversation**: hidden normally
  (`FeatureFlags.isLiveConversationEnabled` false); retained behind
  `DEBUG && MEMORA_ENABLE_LIVE_CONVERSATION` with local Japanese model,
  SpeechAnalyzer recognition and PCM TTS. See `docs/LIVE_CONVERSATION.md`.
- **Calling**: hidden (`FeatureFlags.isCallingEnabled` false); provider/TURN token
  server not connected. Keep `UnconfiguredCallingService` honest.
- **Unconnected services**: cloud storage, ChatGPT MCP screen, Google Drive,
  on-device Whisper, StoreKit purchase, Google/e-mail sign-in, team cloud backend,
  media sync and community Marketplace until configured/deployed. The UI says
  unavailable; never create a placeholder success.
- **Intelligence Layer**: Level 1 deterministic extraction runs asynchronously
  from summaries/notes through durable, revisioned jobs with evidence validation
  and is read by Ask AI/project chat, folder agents, Meeting Brief and living
  documents through scoped, permission-checked context helpers. Level 2 model
  extraction is implemented behind `FeatureFlags.isKnowledgeLevel2Enabled =
  false` and is not run in normal builds until real-model precision is reviewed;
  no real-model extraction quality score exists and all host fixtures make zero
  model calls. See `docs/ARCHITECTURE.md`.
- **Folder drag-and-drop and custom icon**: folder moves use native
  single/batch pickers and context menus; drag-and-drop folder reordering is
  deferred because long-press context menus, scroll tracking and unverified
  device drag sessions conflict. The folder UI uses the 18 built-in monochrome
  template symbols and shows no cover images or cover editor; drag-and-drop and
  uploaded custom icons remain deferred. Sources/records keep their existing
  file and picker flows; no extra decoration is forced.
- **Project workspace photo search**: local Vision OCR up to 30 unread photos on
  open; failed photos stay unread. CLIP embeddings, tags/location indexing and
  real-time CRDT editing are intentionally deferred; shared editing remains
  CloudKit-style snapshots/manual packages.
- **Summary performance**: area preparation/first-part pipeline candidates are
  behind flags/research; no claim of 60-second summary or real API token/cost
  reduction until measured. See `docs/AUDIO_CLOUD_OPERATIONS.md` and Git history.
- **Bridge scale**: 5,000-item cap is verified; 10k/50k remote benchmarks and live
  second-Mac offline reconnect are not run.

## Proposals awaiting approval

- **Transcript search and original-text access (menu-based proposal)**:
  transcript search and the `読みやすく表示` toggle were removed from the normal
  record screen on 2026-12-16 at the user's explicit request (commit `12566659`);
  rows now show `TranscriptReadability.cleaned` by default and editing opens the
  original text. Do not restore visible tab controls without approval. To keep
  the normal surface quiet while recovering those capabilities, the proposed
  next step is to add two conditional entries to the record detail's existing
  `その他` menu when the transcript is non-empty: (1) `文字起こしを検索…` opens a
  native search sheet with query, match count, next/previous navigation and
  scroll/highlight to the matching transcript line; (2) `原文を表示` opens a
  read-only original-text view (selectable/copyable, with optional transient
  line reveal) so cleaned speech remains the default without losing raw access.
  The menu state is ephemeral, does not add a permanent header/toolbar control,
  preserves edit-original behavior and requires explicit UI approval before
  implementation.

## Pre-release / App Store blockers

- **Production identity**: `Project.json` still uses the Bitrig-generated bundle
  identifiers (`app.bitrig.new.811eee03-...`) and App Group
  `group.app.bitrig.new.memora`. Before release, replace them with production
  identifiers, update the widget kind strings (`app.bitrig.memora.*`) together
  with the widget extension and publisher, and re-run the recording/share
  widget checks. `tools/checks/test_release_readiness.py` checks App Group
  consistency and extension bundle prefixes.
- **Apple Sign-In and signing**: Apple Sign-In stays OFF for Personal Team
  development. A paid Apple Developer Program team must enable the App ID
  capability, restore `com.apple.developer.applesignin` in `Project.json` and
  set `FeatureFlags.isAppleSignInEnabled = true` in the same change, then verify
  on a test device. Release archive, provisioning profiles and TestFlight/App
  Store validation have not been run.
- **StoreKit 2 / billing**: `choosePlan`/`startSubscription` currently store a
  local preference and the paywall explicitly says purchase/restore is 準備中.
  Products, StoreKit 2 purchase/restore, receipt/transaction verification,
  credit accounting and server-side entitlement (if cloud services ship) must
  exist before charging or claiming Plus.
- **Cloud backend and services**: no Firebase project, Cloudflare Workers/D1/R2
  deployment, cloud auth, remote account deletion/export backend or Crashlytics
  is configured. `MemoraFirebaseAPIKey`, `MemoraIntelligenceURL`,
  `MemoraMarketplaceURL` and `MemoraGoogleClientID` remain empty on purpose.
  Future adapters belong behind `TeamBackend`, `CloudSharingService`,
  `MemoraIntelligence` and `FirebaseMarketplaceClient`; see
  `docs/ARCHITECTURE.md`. `deleteAccount()` only clears local state until that
  backend exists. The default MCP URL (`https://mcp.memora.app/mcp`) is not a
  verified production endpoint; decide and configure it before release.
- **Device checks**: all physical-device recording, Audio Session, route loss,
  Bluetooth/Omi, Live Activity, haptics, Face ID, VoiceOver speech, real IME,
  Dynamic Type, Reduce Motion/Transparency/Increase Contrast, thermal/battery/
  GPU/FPS and on-device transcription checks remain `Device Pending`.

## Verification gaps / follow-ups

- **Resolved 2026-12-19/20 pre-release pass**: DEBUG-only review sample injection
  and debug reset helpers are now excluded from Release-active code, and
  `release-readiness` statically scans Release-active Swift plus configuration
  (debug hooks, previews, credential patterns, empty unconfigured service keys,
  purpose strings, App Group consistency, Apple entitlement/flag and disabled
  feature flags). `AuthView` now keeps 「このiPhoneで続ける」 visible when the
  sign-in sheet is opened from Settings without the close X. Visual baselines
  were expanded from 18 to 96 (16 surfaces × 3 widths × Light/Dark). Auto QA
  mode now resolves clean-tree changes from an explicit base, the last verified
  commit, CI base or HEAD parent, promotes high-risk production edits to Full,
  and retries one e2e runner-preparation timeout while failing closed if a
  requested visual width is missing.
- **Legacy E2E drift (updated 2026-12-20)**: `tests/screen-polish.e2e.ts` was
  synced to the current Home-default tabs, folder Library, onboarding and auth
  copy; all 8 tests pass and the file joined `FULL_E2E_FILES` together with
  `settings-polish` (5), `people-management` (1), `source-web-citation` (1),
  `ia-folders` (3), `project-source-note` (1), `project-source-office` (1),
  `knowledge-library-visibility` (2), `knowledge-page-history` (1),
  `knowledge-page-url-card` (1), `knowledge-page-workspace-move` (1),
  `knowledge-workspace-ai-import` (1), `project-source-interruption` (1),
  `project-source-note-attach-order` (1), `project-source-recovery` (1),
  `project-source-photo` (1), `project-source-pickers` (1), `source-ask-ai`
  (1), `workspace-journal` (5), `collection-polish` (4), `recording-power`
  (1), `memora` (14), `native-header` (4), `sidebar-glass` (3),
  `uiux-review` (3), `experience-polish` (9), `workflow-polish` (3),
  `minimal-polish` (2), `skill-polish` (2), `ui-polish` (2) and
  `design-refresh` (6) and the earlier verified integration files
  `answer-actions` (3), `calendar-context` (1), `connector-presets` (1),
  `gmail-connection` (1), `journal-failure` (2), `marketplace-discovery` (1),
  `mcp-connection` (1), `notion-connection` (1), `project-chat-citation`
  (1), `answer-layout` (2), `library-selection-layout` (2),
  `draft-protection` (2), `reading-text-motion` (2), `source-audio-citation`
  (1), `uiux-simplification` (2), `waiting-transitions` (1),
  `waiting-evidence` (1), `library-photo-ocr` (1), `markdown-replacement` (2),
  `summary-one-tap` (1), `recording-lifecycle` (3), `summary-modes` (1),
  `adaptive-structured-summary` (1), `background-summary` (1),
  `summary-sample` (1) and `agent-entry` (5), all verified on the final Debug
  build (Full set: 68 files / 159 tests). `summary-polish` (1 runnable) and
  `summary-recovery` (1 runnable) passed their runnable tests but keep skipped
  poster tests outside the Full count. `source-web-real` is synced but opt-in
  `Not Run` until an approved HTTPS URL is supplied.
  `project-source-photo` works around a known e2e driver AX gap: after a saved
  photo note's nested sheet closes, the driver reads a 3-node empty scene while
  the simulator screenshot still shows the folder; the test restarts the app
  between forms and verifies SQLite, OCR, dedup and files directly.
  `library-selection-layout` was retired from its old sample-row layout and
  rewritten for current folder selection, wrapping, selection cancellation and
  folder-search result retention (2/2 pass). Remaining outside Full are the
  blocked `capture-audio-picker`, opt-in `source-web-real`, flag-off poster
  files and the separate visual regression matrix.
- **E2E launch resilience (2026-12-20)**: `launchMemora` now rechecks the launch
  surface once after an app restart when the first fresh-install AX read times
  out (`no read completed`), covering the one transient Full QA failure without
  changing any test assertion. `polish-accessibility` passed again after the
  helper change.
- **Full E2E timeout (2026-12-20)**: after the Full set grew to 68 files / 159
  tests, the monolithic Full QA run timed out at the old 3600s cap after 33
  files / 88 tests passed. The remaining 35 files / 71 tests all passed on the
  same Debug build in a continuation run (159/159 total), while the timeout
  remains recorded as `Failed` in that plan. `FULL_E2E_TIMEOUT_SECONDS` is now
  10800 and covered by `test_qa_mode.py` (10 tests pass).
- **Resolved 2026-12-20 project folder refresh**: root Library grid/list/
  pin/sort/preference persistence, compact folder-workspace summary row,
  batch folder move/delete, dead legacy folder views removed, widget kind and
  sharing container identity centralized for production migration. Host
  `FolderPresentationChecks` joined `next-generation`; `tests/project-folder-management.e2e.ts`
  (3 tests) was added to `FULL_E2E_FILES`, bringing the Full set to **69 files /
  162 tests**. Visual regression now covers **20 surfaces × 3 widths ×
  Light/Dark = 120 baselines** (folder grid/pinned/list/selection, folder
  detail/chat added), with **120/120** comparisons passing on the final build.
  The final Debug build also passed 8 related E2E files / 29 tests and all 14
  host suites; Release build and `bitrig preview` succeeded. The monolithic Full
  E2E run was not rerun for this follow-up; its previous recorded `Failed`
  timeout remains in the history above rather than being rewritten. Existing
  E2E files that depend on 393 pt sheet/keyboard tap geometry were verified on
  the standard 440 pt simulator; 393 pt was covered by the new folder E2E and
  visual regression.
- **Resolved follow-up (2026-12-20 folder reliability and workspace polish)**:
  `FolderDeletionPlan` now makes batch folder deletion atomic across folders,
  records, chats, sources, documents and rules with files retained; manual
  sorting exists with separate pinned/unpinned sibling groups; content-update
  dates flow from descendant records to ancestor folders; folder counts and
  searches use the cached single-pass index; folders support eight covers plus
  automatic; the workspace section switcher is pinned while the summary and
  knowledge line scroll away; and empty folder chat offers only content-derived
  suggestions, creating a chat on first send. `FolderPresentationChecks` now
  also covers chat suggestions and legacy cover decode, and
  `run-knowledge-evaluation.sh` covers five fixed cases including multi-meeting
  budget/owner/due changes. Current E2E, visual baseline and QA counts are
  recorded in `docs/QUALITY_TESTING.md` and `docs/native-polish/design-review.md`.
- **Resolved follow-up (2026-12-21 folder covers hidden by user request)**:
  folder cards/rows, favorites, subfolder rows and the workspace summary are
  now text-only; monochrome cover images, the cover editor sheet/menu and
  `MemoraProjectCover` were removed, while the optional `coverStyle` field
  remains decode-compatible for old documents/backups. Brand Lab keeps its
  DEBUG monochrome artwork study without project adoption claims. Tests and
  visual baselines were synchronized (current counts in
  `docs/QUALITY_TESTING.md` and `docs/native-polish/design-review.md`).
- **Resolved follow-up (2026-12-23 scroll footer, folder overview, settings and
  icons)**: root scrolling continuously collapses the tab row and capture plus
  into the composer footer (案A); folder workspaces default to a cached 概要;
  Settings is grouped into profile plus 録音/AI/つながり/このiPhone/サポート;
  folders use 18 monochrome template symbols; and source rows show official
  YouTube/GitHub/Notion/Figma logos only for certain services. Details,
  accepted warnings, measurements and verification are recorded in
  `docs/native-polish/design-review.md`, `DESIGN.md`, `docs/NATIVE_QUALITY.md`
  and `docs/QUALITY_TESTING.md`.
- **Recorded pre-release checks**: `pre-release-dataset` builds 500 meetings,
  30 folders, 100 people, 100 web + 50 PDF sources, 200 conversations and 300
  tasks from production value types in memory and checks edge cases, Codable
  round-trip, ranking/search/grouping, same-name person isolation, retrieval
  workspace/person scope, recent-edit invalidation and 1k/5k/10k/50k scaling.
  It is a host fixture, not simulator/device data; 50k-scale device behavior is
  not claimed.
- **Document picker on the Xcode simulator**: `capture-audio-picker.e2e.ts`
  remains `Blocked` after two same-cause attempts. After the out-of-process
  document picker Cancel, the e2e accessibility bridge returns only an empty
  3-node app scene; an `app.open()` reattach fallback was tried and still failed
  (partial sheet tree led to a microphone alert). Manual built-in simulator
  verification returns to Home with menu/plus visible. No further retry was
  made per the two-attempt rule; the test is not counted as a pass.

- **Resolved 2026-12-19**: the previous Xcode 27.3/CoreSimulator `1174.21`
  mismatch (`simctl` timed out) was cleared without OS/Xcode/runtime/signing or
  admin changes; CoreSimulator now reports `1215.3` matching `simctl`.
  `xcrun simctl` and `xctrace` work and the existing deterministic `tests/` E2E
  runner operates on a dedicated iPhone 18 Pro Max simulator. `idb` remains
  absent and `Project.json` has no XCTest target, so native XCUITest/
  `performAccessibilityAudit` are still not a supported runner path; see
  `docs/QUALITY_TESTING.md` for commands, environment limits and artifacts.
- **Resolved follow-up (2026-12-24 footer, overview and icon refinements)**:
  footer composer background now extends only into the capture slot with one
  corner radius and a trailing action that follows it; settlement uses a
  display link, programmatic/short-list top restore is independent of the
  scroll driver, bottom bounce uses the correct ScrollGeometry travel, and
  collapsed tabs/plus leave AX/hit testing. Folder overview shows pre-limit
  task/question/decision totals, a three-row subfolder section before recent
  files, MemoraSectionHeading-style headings with subdued counts and compact
  spacing, and source thumbnails in recent files. List-mode folder rows again
  read name/counts/update/pin in VoiceOver; imported recordings use the
  waveform glyph and settings/sidebar/folder AI actions use semantic icons.
  Verified: 28/28 host suites, native-polish 0 blockers, Debug
  `1798091132477-78BAB7D5` / Release `1798091431479-A54A2019`, Full E2E
  182/182 after one expectation update + same-build rerun (78 files), visual
  baselines 156/156 (36 reviewed updates), leak scan, 393pt AX/RM/RT checks and
  DEBUG-only next-meeting screen preview (Release hook absent). Physical
  device checks remain `Device Pending`; real calendar-permitted UI and real
  external services/LLM remain `Not Run`. See `docs/native-polish/design-review.md`
  and `docs/QUALITY_TESTING.md`.
- **Device Pending** (no test-dedicated iPhone assumed; physical device
  operations require the user's explicit permission): real recording/audio
  session/background recovery, microphone and speech recognition quality, Live
  Activity/widget, QR camera and Omi Bluetooth, HealthKit/permissions,
  VoiceOver speech/rotor, real keyboard/IME, Dynamic Type on device, Reduce
  Motion/Transparency/Increase Contrast on device, GPU/thermal/battery/FPS
  measurements, on-device transcription performance and StoreKit/sign-in.
- Real external services (AI providers, Gmail/Google/Notion/Calendar/CloudKit,
  paid API comparisons) require explicit credentials/permission and are not run
  automatically. Keep fixture/mock-based checks clearly labelled as such.
- Docs cleanup: keep the surviving canonical docs linked and protected;
  historical artifacts live in Git history rather than the working tree.
