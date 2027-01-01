# Memora — OpenCode implementation and phase status

Updated 2026-12-19. This replaces the long chronological work log; earlier
progress remains in Git history. The canonical standards are
`docs/NATIVE_QUALITY.md` (UI/interaction/performance/testing), `DESIGN.md`
(visual/IA system), `docs/ARCHITECTURE.md` (data/security/AI boundaries) and
`docs/QUALITY_TESTING.md` (modes, evidence and artifact policy).

## Workflow

- Work directly on `main`, or in one worktree per lane under the parallel plan
  in `AGENTS.md`; never force-push or rewrite history.
- Read `AGENTS.md` for repository rules and `docs/CODEX_OPENCODE_WORKFLOW.md` for
  the bounded supervisor workflow (`/opt/homebrew/bin/python3.12 tools/supervisor/run.py`).
- Before UI/design-token/copy/motion changes load the `memora-design-review`
  skill, run `bash tools/checks/run-native-polish-checks.sh`, and update evidence
  under `docs/native-polish/`.
- After app-affecting changes: build with `bitrig build`, run relevant host
  suites, update `bitrig preview -platform iOS`, and commit/push only intended
  files.
- Run the autonomous QA loop (implement → host/static checks → `bitrig build` →
  dedicated simulator UI operation → screenshots/logs → visual evaluation →
  regression → fix/re-verify → final diff → commit/push `main`) using Quick,
  Standard or Full mode from the change scope. Never delete/weaken a failing test
  to pass; stop after two same-cause repair attempts and record the gap.
- Record claims with the evidence split (`Verified` / `Implemented` / `Blocked`
  / `Device Pending` / `Not Run` / `Failed`) and the named environment; never
  promote compilation or a host fixture to device/visual/API proof. Do not wait
  or poll for a physical device; operate one only with explicit permission.

## Phase status

- **Foundation / consolidation**: complete for this pass. Native Quality is one
  canonical doc referenced by `DESIGN.md` and the shortened `AGENTS.md`;
  architecture/security boundaries are consolidated in `docs/ARCHITECTURE.md`;
  historical root plans/reports and unused documentation media were removed.
- **Native interaction**: semantic haptics only (global tap/swipe installer
  retired); drawer gesture axis lock, velocity-continuous settle/reversal and
  semantic selection feedback; tab lens/B — Flow behavior retained.
- **Reading/performance**: transcript active-line lookup uses a cached min-tree
  index (`TranscriptActiveSegmentIndexCache`, rebuilt only when segment
  identities/timestamps change; O(log n) lookup, exact
  `last { timestamp <= time }` parity for duplicates, missing, unsorted and
  non-finite timestamps; 1/3/8/24 h synthetic fixtures); timestamp aligns with
  the first speaker baseline at regular sizes and stacks at AX sizes; HomeMinutes
  paged-prefix parity is checked through 50,000 records.
- **B — Flow visibility/constraints**: centralized blocking-presentation state;
  disabled/stopped under Reduce Transparency and critical thermal, capped at
  30 fps under low power/serious thermal; approved production visuals kept.
- **Autonomous QA (2026-12-19)**: CoreSimulator `1215.3` matches Xcode 27.3
  `simctl` again; Bitrig 0.37.2 Simulator Use operates the built-in simulator,
  and the existing `tests/` E2E runner works on a dedicated Xcode simulator with
  a Bitrig-built app. `tools/checks/run-qa-mode.py` defines Quick/Standard/Full
  modes, `tools/checks/visual_regression.py` compares deterministic captures
  against minimal reviewed baselines, and logs/screenshots/videos stay under the
  external artifact policy. Verified deterministic journeys include root tab
  navigation, screen samples, accessibility/polish, chat/agent approval, capture
  menu layout, recording lifecycle, draft protection, summary modes/recovery/
  polish/one-tap and archive/project persistence; the native document-picker
  cancel E2E remains a documented simulator-driver `Blocked` gap (manually
  verified in the built-in simulator). Quick, Standard and Full modes were all
  run to completion in that pass: Full exited 0 with 11 Verified, 0 Failed,
  0 Blocked and 1 Device Pending (then 12/12 host suites, Debug/Release builds,
  29 E2E tests, 18/18 visual baselines, leak scan clean). Physical-device/real-service/
  VoiceOver/GPU evidence remains Device Pending or not run as listed in
  `docs/QUALITY_TESTING.md` and `docs/IMPROVEMENT_BACKLOG.md`.
- **Pre-release product quality audit (2026-12-19/20)**: expanded host gates to
  14 suites, adding `release-readiness` (Release-active debug/preview/secret and
  entitlement/App Group contracts) and `pre-release-dataset` (deterministic
  500-meeting / 30-folder / 100-person / 100-web / 50-PDF / 200-conversation /
  300-task corpus, edge cases, Codable round-trip, search/retrieval isolation,
  recent-edit invalidation, 1k–50k scaling). Auto QA mode now handles clean-tree
  commits through explicit base, last-verified marker, CI base or parent,
  promotes high-risk production edits to Full, retries one runner-preparation
  timeout and fails closed when a visual width is missing. Visual regression
  covers 96 reviewed baselines across 16 surfaces, 3 widths and Light/Dark.
  Found and fixed `AuthView` hiding the local continue control when sign-in is
  opened from Settings, and excluded review sample injection/debug reset code
  from Release-active code. Added integration E2E passes for answer actions,
  calendar context, connectors, Gmail/MCP/Notion unconfigured states,
  marketplace discovery, project chat citation and journal archive.
  `screen-polish` was synced to the current Home/folder/auth/onboarding flow
  (8/8), and `settings-polish`, `people-management`, `source-web-citation`,
  `ia-folders` (3/3), `project-source-note`, `project-source-office`,
  `knowledge-library-visibility` (2/2), `knowledge-page-history`,
  `knowledge-page-url-card`, `knowledge-page-workspace-move`,
  `knowledge-workspace-ai-import`, `project-source-interruption`,
  `project-source-note-attach-order`, `project-source-recovery`,
  `project-source-photo`, `project-source-pickers`, `source-ask-ai`,
  `workspace-journal` (5/5), `collection-polish` (4/4), `recording-power`,
  `memora` (14/14), `native-header` (4/4), `sidebar-glass` (3/3),
  `uiux-review` (3/3), `experience-polish` (9/9), `workflow-polish` (3/3),
  `minimal-polish` (2/2), `skill-polish` (2/2), `ui-polish` (2/2) and
  `design-refresh` (6/6) were verified; the earlier passing integration files
  `answer-actions` (3), `calendar-context` (1), `connector-presets` (1),
  `gmail-connection` (1), `journal-failure` (2), `marketplace-discovery` (1),
  `mcp-connection` (1), `notion-connection` (1) and `project-chat-citation` (1)
  were added to the maintained list; `answer-layout` (2),
  `library-selection-layout` (2, replaced with current folder selection/search
  regression), `draft-protection` (2), `reading-text-motion` (2),
  `source-audio-citation`, `uiux-simplification` (2), `waiting-transitions`,
  `waiting-evidence`, `library-photo-ocr`, `markdown-replacement` (2),
  `summary-one-tap`, `recording-lifecycle` (3), `summary-modes`,
  `adaptive-structured-summary`, `background-summary`, `summary-sample` and
  `agent-entry` (5, synced to device selection, external recorder settings and
  Omi review states) were verified, bringing the Full E2E set to 68 files /
  159 tests. `summary-polish` and `summary-recovery` each had their runnable
  test verified separately; their flag-off poster tests stay skipped and are not
  counted. `source-web-real` is synced but stays opt-in
  `Not Run` without an approved URL. `release-readiness` now also scans widget/share
  extension sources and validates all three PrivacyInfo.xcprivacy manifests; the
  Release binary was checked to exclude debug sample strings and symbols.
  Remaining legacy drift is resolved: `library-selection-layout` now tests the
  current folder selection/search UI. Only the document-picker Cancel driver
  gap (`capture-audio-picker`) and opt-in `source-web-real` remain outside the
  Full set, alongside flag-off poster tests and the separate visual matrix.
  App Store
  release blockers (production identifiers, paid-team Apple Sign-In, StoreKit 2,
  cloud/team backend, physical-device checks) are listed there and in
  `ARCHITECTURE.md`. The latest detached Full QA run completed host/static/build/
  visual steps (14/14 host suites, 96/96 visual baselines) but its monolithic
  `full-e2e` step hit the old 3600s cap after 33 files / 88 tests passed; the
  remaining 35 files / 71 tests passed on the same Debug build in a continuation
  run (68 files / 159 tests total). The timeout is now 10800s with a QA unit
  test, and the timeout `Failed` remains recorded rather than hidden.
- **Project folder refresh (2026-12-20)**: Library root defaults to a
  responsive two-column grid (`LazyVGrid`, 2 columns at 375/393/440 pt, up to
  6 on wide containers, 1 at accessibility text sizes) with a persisted
  grid/list switch, pinned-first sorting by updated/created/name in either
  direction, per-kind counts and latest activity from one cached
  `FolderSummaryIndex`, and folder multi-selection with batch move/delete
  (native confirmation, files preserved). Folder workspace gets a compact
  summary row (cover, counts, latest update, parent path) and reuses the same
  summary snapshot for subfolder rows. Superseded `ProjectCard`,
  `ProjectListRow` and `folderEntryCounts()` were removed. `FolderPresentationChecks`
  covers layout rules, sorting, legacy decode, production folder-name search
  and 500/1k/5k/10k-folder host fixtures; `tests/project-folder-management.e2e.ts`
  (3 tests) passed on the dedicated 393 pt simulator for
  grid/list/persistence/pin/sort/rename/search, multi-selection move/delete
  and accessibility XXXL single-column layout. Visual regression captures for
  grid, pinned, list, selection, folder detail and folder chat were reviewed
  across 375/393/440 pt Light/Dark and all 120/120 comparisons passed;
  folder-workspace selection now hides the root footer via
  `RootNavigation.searchCoversScreen` as well. Final Debug build
  `1797764499803-811EFA8E` passed 8 related E2E files / 29 tests on the 440 pt
  simulator (including the new 3-test folder file), the 120/120 visual
  comparison across 375/393/440 pt Light/Dark, and the 14/14 host quality run;
  Release `1797767719540-92BCF82B` and `bitrig preview` succeeded. Exact counts
  and limits are in `docs/QUALITY_TESTING.md` and the design decisions in
  `docs/native-polish/design-review.md`.
- **Folder reliability, cover, pinned header and chat suggestions (2026-12-20)**:
  atomic multi-folder deletion (`FolderDeletionPlan` + one `persistBatch`, files
  move to the nearest surviving ancestor or unfiled, failed writes leave every
  collection unchanged), manual folder order with pinned/unpinned groups and
  hidden reorder outside the Library root, content-dated activity
  (`Meeting.updatedAt`/fallback `createdAt`) propagated from descendants, cached
  entry counts/children/depths, eight monochrome covers plus automatic in a
  native sheet (`MemoraSpace.coverStyle` optional), pinned folder-workspace
  section header with scrolling summary/knowledge intro, and content-derived
  chat suggestions (max three, none for empty folders; staging only fills the
  composer and the first send creates the conversation). DEBUG-only
  `FolderReviewSamples` adds 18 review folders from Settings diagnostics.
  Verification: `run-quality-checks.sh` 14/14 host suites, visual regression
  138/138 (`23 surfaces x 3 widths x Light/Dark`), folder/workspace E2E 14/14
  at 393 pt (440 pt 13/14 in the first run, review-fixture scroll test fixed
  and passed on both widths on retest), Debug `1797778534851-C62911C5`,
  Release `1797781299141-B1DF2B5A` and `bitrig preview -platform iOS` succeeded.
  Stale standalone host fixtures (`run-recording-media-checks.py` and
  `run-composer-request-checks.py`) were synced and pass on the final source.
  Exact counts and decisions are recorded in `docs/QUALITY_TESTING.md` and
  `docs/native-polish/design-review.md`.
- **Folder covers hidden (2026-12-21, explicit user request)**: removed the
  monochrome cover images from Library folder cards/rows, favorite folders,
  workspace subfolder rows and the folder-workspace summary; deleted
  `MemoraProjectCover` and `FolderCoverSheet` and the `カバーを変更` menu/sheet
  actions. `MemoraSpace.coverStyle` stays optional for old document/backup
  decode compatibility only. Brand Lab keeps its DEBUG monochrome artwork
  study without claiming project-list adoption. Static/contract tests, the
  replaced folder E2E check and visual regression baselines were updated;
  verification is recorded in `docs/QUALITY_TESTING.md` and the newest design
  decisions in `docs/native-polish/design-review.md`.
- **Intelligence Layer and evaluation docs (2026-12-20)**: architecture and
  backlog text were corrected to match the implemented Level 1 extraction and
  the flag-gated Level 2 model path rather than the older "not implemented"
  wording. Host evidence: `run-knowledge-evaluation.sh` (5 fixed cases
  including a two-meeting budget/owner/due-date change,
  precision/recall/evidence 1.0, zero duplicates/overwrites/forbidden values/
  scope leaks/unauthorised sends, 0 model calls), `run-knowledge-core-checks.sh`
  (core/context/pack/diff/living document/scale 100/1k/10k/Level 2 validation),
  `AdaptiveSummaryQualityChecks` (27 content fixtures, expected facts 57/57,
  placeholder sections 0, 59 profiles), `run-generation-quality-checks.sh`
  (18 cases, 0 failures), and `run-summary-evaluation-checks.py` (offline
  J-MeetEval pin audit, 0 API requests). Real-model summary/knowledge quality
  remains `Not Run`; no credentials or paid calls were used.
- **Production-identity preparation (2026-12-20)**: widget kinds and the iCloud
  sharing container are centralized in `Shared/MemoraAppIdentity.swift` and
  covered by `test_release_readiness.py`; production migration steps (bundle
  IDs, App Group, Apple Sign-In, service keys, StoreKit/backend seams) are in
  `docs/ARCHITECTURE.md` and `docs/IMPROVEMENT_BACKLOG.md`. No production
  identifiers, cloud services or paid APIs were changed.
- **Pre-release data/performance/QA pass (2026-12-21)**: atomic mixed
  record/document/source filing (`FolderFilingPlan`), folder-deletion runtime
  state and draft append in the same transaction, ID-deduplicated AI-scope chat
  candidate cache with the requested priority and subfolder-OFF behavior,
  accurate automatic-summary completion messages (including waiting screen),
  linear folder subtree calculation and canonical media-path resolution.
  `run-quality-checks.sh` now runs 27 host suites (recording media/finalization/
  start/checkpoint/chunk/coordinator/microphone, audio playback, composer
  request, editor recovery, navigation-engine migration, attachment import and
  project search quality added), all passing; `FolderScaleChecks` measures
  normal/heavy/stress fixtures; full E2E runs 72 files / 171 tests with
  per-file checkpoints, resume/retry, source/build matching and distinct
  initial-failure history (170/171 first pass, single AX-empty-scene failure
  rerun to 171/171); visual regression is 132/132 on the final build after
  visually reviewing 60 updated baselines. Japanese generation fixtures are
  28 cases and annotated gold is 34 cases; real-model evaluation remains
  `Not Run`. Exact evidence is in `docs/QUALITY_TESTING.md` and
  `docs/native-polish/design-review.md`.
- **Backlog**: see `docs/IMPROVEMENT_BACKLOG.md`.

## Canonical references

- `docs/NATIVE_QUALITY.md` — UI, Liquid Glass, interaction, motion, haptics,
  reading, accessibility, performance, tests, anti-slop, UI DoD.
- `DESIGN.md` — current visual and information architecture specification.
- `docs/ARCHITECTURE.md` — data, privacy/security, AI/Bridge/MCP, feature flags.
- `docs/QUALITY_TESTING.md` — suites, evidence limits and environment blockers.
- `docs/THIRD_PARTY.md`, `docs/PRICING.md`, `docs/BRANDING.md`,
  `docs/LUCIDE_ICONS.md`, `docs/CONNECTOR_LOGOS.md`.
- Feature docs: Ask AI, MCP, Live conversation, adaptive summary, Figma,
  design review evidence under `docs/` as indexed by `AGENTS.md`.
- **Search/folder/save performance pass (2026-12-22)**: folder entry indexes,
  cached evidence dictionary, single-sort search with off-main snapshots/cancel,
  cached source fingerprints, meeting order cache, date/time-zone folder chat
  cache keys, deferred startup maintenance, conditional folder-deletion writes
  and async batch encoding; 27/27 host suites and targeted simulator E2E
  (folder bulk/deletion/scope, cache refresh, chat save failure, progress
  probe, recording recovery, tab navigation, selection, search states) pass.
  Full QA (`run-qa-mode.py --mode full`) passed 27/27 host suites, 3-width
  visual regression, leak scan and 174/174 Full E2E tests after one test-fixture
  rollback-key update (initial 3 failures retained in `full-qa-final`).
  Measurement evidence is in `docs/PERFORMANCE_OPTIMIZATION.md`; device audio/
  thermal/battery and real LLM remain `Device Pending` / `Not Run`.
- **Async persistence and early local search (2026-12-22)**: `persistBatchAsync`
  now re-snapshots the record revision after detached encoding and rebuilds when
  a newer save landed, so a recording save cannot overwrite a later summary,
  edit or delete; it also re-checks the protected-store gate after the encode
  and leaves the recovery draft untouched. Library and folder search publish
  local title/meeting matches immediately while source-text matching continues
  in parallel over a folder-scoped snapshot. Verification: 28/28 host suites
  (including `async-persistence`), native-polish (0 blockers), leak scan,
  `test_qa_mode.py` 13/13, Debug `1797896041532-BC0007D4` / Release
  `1797897168730-C3046AB7` builds, `bitrig preview -platform iOS`, and
  targeted 440pt E2E 11/11 after one engine-only retry on
  `folder-cache-refresh` (initial failure was device-selection ambiguity, not
  an app assertion). Full E2E/visual matrix were not rerun for this delta;
  device and real-model checks remain `Device Pending` / `Not Run`.
- **Large-dataset remeasurement and dedicated-simulator E2E (2026-12-22)**:
  large 10% text-coverage Release measurements completed before/after on a
  dedicated simulator (`perf-large-base10.json` / `perf-large-after10.json`;
  launch-ready median 117.96 → 125.43 ms, source-text search 40.74 → 47.55 ms,
  new local-first display 44.47 ms; single run, no improvement claim, details
  in `docs/PERFORMANCE_OPTIMIZATION.md`). Small-after/medium were `Failed` by
  simulator keyboard-focus driver errors and 50%/100% text coverage was
  `Not Run`. Final Debug `1797896041532-BC0007D4` passed 7 files / 21 tests
  (including `root-tab-navigation`, `folder-cache-refresh`,
  `recording-lifecycle`, `project-chat-save-failure`, `collection-polish`,
  `library-photo-ocr`) on the dedicated 440pt simulator; 28/28 host suites,
  native-polish checks, design audits and leak scan passed. Search staging
  review is recorded in `docs/native-polish/design-review.md`. Full QA/Full E2E
  and 3-width visual regression remain `Not Run` for this HEAD; device audio/
  thermal/battery/GPU and real LLM remain `Device Pending` / `Not Run`.
- **Whole-app continuation pass (2026-12-22 evening)**: uncommitted recording
  row/journal isolation with atomic recovery repair (`df79b6b6`), request-tagged
  staged search snapshots with ordered additions and no identical reassignment
  (`b0e68de6`), incremental single-record aggregate/search/order updates and
  yielding startup housekeeping stages (`deba6800`), focus-confirmed performance
  harness with XLarge dataset (`ef1277e7`), and bounded source-context cache
  with interrupted saved-record status normalization (`631f8059`). Final Full
  QA (`full-qa-phase2-final2`) passed 28/28 host suites, 75 files / 174/174 Full
  E2E tests in the first attempt, 132/132 reviewed 3-width visual baselines,
  leak scan, native-polish checks and Debug/Release builds; no failures, no
  blocked items, physical-device checks `Device Pending`. All results are in
  `docs/QUALITY_TESTING.md`; measurements are in
  `docs/PERFORMANCE_OPTIMIZATION.md`; search-state design review is in
  `docs/native-polish/design-review.md`.
- **Performance matrix completion (2026-12-23 evening)**: completed the remaining
  XLarge 50%/100% before/after cells on the dedicated 440pt simulator with the
  unchanged app source (`631f8059` / Release `1797946925008-B0C58ED4`). Added an
  optional `MEMORA_PERF_SEARCH_TIMEOUT_MS` override (default 15000ms) to
  `tools/measurement/performance.e2e.ts` after the XLarge100 baseline first
  attempt failed at the default visibility timeout; the retry with 60000ms
  completed. All matrix cells now exist, but XLarge100 first uncached source
  search remains ~11.85s (and XLarge50 ~3.66s), while repeated cached searches
  drop to ~0.12–0.22s. Host `ps` sampling for the additional cells is recorded
  in `docs/PERFORMANCE_OPTIMIZATION.md`; only the measurement harness and docs
  changed, so final Full QA evidence for app source `631f8059` remains valid.
  Full XLarge100 baseline first-attempt failure and retry are recorded
  separately; device checks remain `Device Pending` and real LLM/services
  remain `Not Run`.
- **Scroll footer, folder overview, settings and icon follow-up (2026-12-23/24)**:
  implemented the approved five-step pass on `main`: Step 0 fixes (`e766d15c`),
  continuous root footer collapse (`f628bf84`), cached folder `概要` as the
  default workspace tab (`34474b3f`), settings profile + five-group IA
  (`879e9e25`), and 18 monochrome template folder symbols plus official
  YouTube/GitHub/Notion/Figma source logos (`5b4945fe`). Step 5 updated
  `DESIGN.md`, `AGENTS.md`, `docs/NATIVE_QUALITY.md`, `docs/QUALITY_TESTING.md`,
  `docs/THIRD_PARTY.md`, `docs/IMPROVEMENT_BACKLOG.md`, the design review and
  reviewed visual baselines (25 surfaces × 3 widths × 2 appearances = 150).
  Final verification: 28/28 host suites, native-polish 0 blockers (known
  accepted `RootTabCollapseChrome.swift:32` scaleEffect warning recorded),
  backup-restore checks, Debug/Release builds, 78 Full E2E files / **181/181
  tests** after correcting 5 spec-outdated test expectations and recovering
  from 5 simulator environment failures (all first-attempt logs retained), and
  final-build visual regression **150/150**. Physical-device glass/FPS/
  VoiceOver/haptics/IME and real services/LLM remain `Device Pending` /
  `Not Run`; details are in `docs/QUALITY_TESTING.md` and
  `docs/native-polish/design-review.md`.
- **Ask AI attachment icon cleanup (2026-12-24)**: removed the opaque
  `MemoraPalette.card` circular backing from `AIComposerAttachmentButton` and
  set the paperclip explicitly to `MemoraPalette.textPrimary`; the 44pt target,
  menu/sheet behavior, labels and identifiers are unchanged. Updated the host
  presentation contract, `DESIGN.md`, targeted E2E (`chat-surface` 3/3,
  `agent-entry` 5/5, `design-refresh` 6/6, `sidebar-glass` 3/3), and the 102
  reviewed Light/Dark × 375/393/440pt composer-visible baselines; final visual
  regression is 150/150 and Debug/Release builds pass. See
  `docs/native-polish/design-review.md` and `docs/QUALITY_TESTING.md`.
- **Footer collapse, folder overview and list/icon follow-up (2026-12-24)**:
  implemented the approved 4 steps on `main` (`0b02ce76`, `5cf7f88d`,
  `e024400b`, Step 4 docs/visual/QA commit): composer background grows only
  into the capture slot with equal corners and trailing action offset,
  display-link settle and corrected `ScrollGeometry` max distance, collapsed
  chrome removed from AX/hit testing, overview pre-limit totals/subfolder
  section/heading hierarchy/source thumbnails, list-row VoiceOver detail
  restored, import waveform and semantic icons, plus docs and reviewed
  baselines (26 surfaces × 3 widths × 2 appearances = 156). Final Full QA:
  28/28 host suites, native-polish 0 blockers (known accepted
  `RootTabCollapseChrome.swift:33` warning), Debug `1798091132477-78BAB7D5` /
  Release `1798091431479-A54A2019`, 78 Full E2E files / 182/182 tests after
  correcting one outdated collapsed-tab expectation and rerunning
  `project-folder-management` 10/10 on the same build, visual 156/156, leak
  scan clean. 393pt AX XXXL, Reduce Motion/Transparency, DEBUG-only fixed
  next-meeting preview and before/mid/after footer evidence were verified;
  physical devices remain `Device Pending` and real calendar-permitted UI,
  paid APIs/LLM, accounts/OAuth/purchases/Office drawing remain `Not Run`.
  Details are in `docs/native-polish/design-review.md` and
  `docs/QUALITY_TESTING.md`.

## 2026-12-29 Memora 朝の見直し（12月29日）

- §1: `morning_fix.patch` を原文保存して `git apply --3way --index` で適用（`3449c8a5`）。Debug 初回 `1798501975695-7FC41608`、手直し後 Debug `1798514931172-8EE947FD` / Release `1798518087782-EAB61EC4` が成功（`Menu` 内の無効な `Toggle` 4箇所も `.toggleStyle(.button)` に修正）。
- §2: 朝やけの本番 Ask AI を7状態×Light/Dark×375/393/440の42枚に再取得し、旧ブルーの docs 画像・動画・contact sheetを置換。固定視覚基準 `qa-ask-thinking` / `qa-ask-answering` を4枚追加。
- §3: 81/81 の古い視覚基準を再取得し、意図した変更・アニメーション位相57枚と新規4枚を加えて346/346合格。タイトル未確認は `notCaptured` として失敗扱い、ダーク検査は短いスイッチとノブ・トラックのコントラストも検査。要約設定のダークスイッチ、タスク空状態の湯気残像、Help→`ロックと外部送信` の戻り不具合を修正。
- §4: 開閉矢印の統一（Skills / RecordAIEdit / 残るフォーム行）、検索付き画面の下部フロストと最終行マージン、参加者未選択円のダーク視認性、Undo トーストの `.alert - 1`・プライバシー非表示・キーボード回避を修正し、シート/アラート/キーボードのプローブで確認。
- §5: `FULL_E2E_FILES` 84ファイル191テストを4台の440ptシミュレーターで一括実行。初回 `4D8BD8DF` は162/191合格（21ファイル失敗）で、原因のアプリ不具合（`Menu` 内の無効な Toggle 4箇所）と古いテスト期待を修正。最終 Debug `8EE947FD` で失敗21ファイル中15ファイル44テストを再実行し44/44合格（詳細は `docs/QUALITY_TESTING.md`）。
- 境界: 有料AIなし。実機 VoiceOver実読み上げ・ロック画面/アプリスイッチャー実スナップショット・GPU/電池/発熱は `Device Pending`、実サービス/LLMは `Not Run`。

## 2026-12-29 Memora 録音の守りと、足りない絵（午後）

- §0–1: `Memora_more_kit.zip` の `deep_fix.patch`（133ファイル）を確認して `git apply --3way --index` で適用（`2650e987`、競合なし）。録音チェック10本は全合格で、新規 `RecordingInputSwitchChecks` を `run-quality-checks.py` に追加（連続切り替え1回通知、切り替え中の一時停止、2回失敗で一時停止＋通知、既存の一時停止は非再開）。実機の経路切り替えは `Device Pending`。
- §2: 15枚の絵を使用画面で375/440pt × Light/Darkに撮影・レビューし、基準60枚を追加。用語集・ジャーナル保管・調査テーマの一覧内余白を詰め、375ptの調査テーマ題名切れを解消。Omiペアリングの2カードの2行以内を確認。`qa-glossary-393` も再取得。
- §3: AX XXXL 393ptの9画面×Light/Dark 18枚を追加。Ask AI候補カードとコンポーザーの重なりを見出し余白調整で解消。大きい文字の録音・議事録・タスク編集・設定は追加修正不要と確認。文字起こしはスクロール後のマーカーで撮影可能にした。
- §4: 未使用4部品（`FolderWorkspaceSummaryRow`、`LibraryKnowledgeCard`、`WorkspaceSelectionRow`、`JournalSummaryView`）を削除し、テストを現行部品へ変更、baseline JSONとdocs参照を更新。
- §5: 最終 HEAD は `4e4b6a48`（同時追加の `e2186200` を保持）。ビルドは Debug `1798536731603-4260AC8D` / Release `1798537244011-1D205285`。ホストは `run-quality-checks.sh` 全体が他タスクの作業ツリー変更で `sourceChanged` 中断となり完走 Not Run（影響する個別スイート・契約テストは合格）、native-polish blocker 0、leak scan clean、個別契約テスト合格、視覚基準426枚（新規78・更新2）。Full E2E は試行1が178合格・7失敗・1中断・5未実行、試行2が187合格・4失敗（修正後4件を個別に4/4合格）、試行3は他タスクの再ビルドでビルドフォルダが削除され `App binary not found` で不成立。最終HEADでの全191件一括合格は Not Run（未完了）で、直近完全実行は187合格・4失敗。

## 2026-12-29 Memora 新しい見た目（全ページ）

- 指定の `look.patch` を `e2186200` で適用し、`909cc4a4` / `c207483e` で競合・色面・設定プロフィールカード・Helpパネル・録音待機/失敗の全面カバーを仕上げた。最終ビルドは Debug `1798543176206-FC09A7EC` / Release `1798545557100-3339D5CC`（`Shared/MemoraTone.swift` の色値と `Shared/MemoraFolderGlyphs.swift` のグリフパスは未変更）。
- 7色カード・表紙・録音・議事録をLight/Darkで確認し、375/393/440ptのトーンカバーと色と図柄ピッカー48枚、追加画面228枚を含む視覚基準702枚へ更新（compare 702/702）。アクセシビリティ設定（Increase Contrast / Reduce Transparency / Reduce Motion）同時有効の375pt主要4画面も確認。
- 旧フォルダ色・バックアップ・Todayスワイプ・移動時カラー更新・100フォルダ/1,000記録スクロール性能（回帰なし）を確認。`run-quality-checks.sh` は36/36スイート合格（`caf2dc7a`）、視覚基準は702/702合格（`dark_control_contrast.py` 351枚）。最終Debug `1798543176206-FC09A7EC` のFull E2Eは84ファイル193テストで184合格・9失敗（フレーキー9件は同一ビルド・同一テストコミットで個別に9/9合格、単発一括は未達）。詳細とテスト安定化の記録は `docs/QUALITY_TESTING.md`。

## 2026-12-30 Memora 次の一式（最終）

- `Memora_next_kit.zip` を `f2621578` で適用し、`62f60c00`〜`ce908c84` で不具合・テスト期待・視覚基準を修正。最終アプリ修正は `ab6af19b`（Ask AIの読書位置をタブ復帰で保持）、最終テスト修正は `0f6b8218`。最終ビルドは Debug `1798609253202-E51EAF03` / Release `1798609803287-7C738A5F`（成功、既知の AppIntents metadata warning 1件）。`bitrig preview -platform iOS` も成功。
- 指示により全E2E一括は途中から停止し、最終ビルドでは `next-kit` 6/7（残り1件は単独再実行で合格＝たまに落ちる）、`review-fixes --grep backup` 3/3、`recording-power` 1/1、`recording-lifecycle` 3/3、`cloud-consent` 1/1（1回再実行で合格）、`root-tab` 読書位置 1/1（1回再実行で合格）を確認。最終ビルドでの全85ファイル201テスト一括は公開前の1回だけ実施予定で **Not Run**。
- ホスト `run-quality-checks.sh` は 35/36 合格後、同時実行負荷で落ちた `next-generation` を単独再実行して exit 0、`run-task-draft-checks.sh` も exit 0、`run-native-polish-checks.sh` も exit 0。視覚は702/702 compare合格・190枚更新済み（追加撮り直しなし）、`dark_control_contrast.py` 351枚合格。
- 実機・実サービス・有料AIは未使用。実機項目は `Device Pending`、実LLM/アカウント/課金/Office実描画は `Not Run`。

## 2026-12-30 Memora 動きの仕上げ

- `Memora_motion_kit.zip` の `motion.html` を確認し、`small.patch` を `8fe1ee6b` で適用。動き本体 `0ccc558f`、基準画像 `f03711d3`、デザイン token 修正 `78c0bc9a`、Reduce Motion ガード／サイドバー修正 `831c8c94`、基準取得安定化 `c16d3858`。最終ビルドは Debug `1798618583625-D3E0D5D5` / Release `1798618891625-58980764`（成功、既知の AppIntents metadata warning 1件）。`bitrig preview -platform iOS` 成功。
- 実装: Ask AI 読書カード・送信質問・声入力マイク・読み上げ強調、待機表紙の実進捗、録音の点／再開、要約完成カーテン、フォルダヘッダー縮小、話者名パルス、見出しばね、再生バーのピンチ波形、再生速度ダイヤル、色リップル、日ストリップ、会議カード、1日の線、タスク完了、選択丸、写真の手札、空状態の絵、ロック解除の幕、押し込み統一、アイコンの swap/tap 接続。7・9・19・20の伸び・22・27 の一部は理由付きで見送り／簡略化（詳細は `docs/QUALITY_TESTING.md`）。
- 検証: 新規基準10枚（440pt Light/Dark×5画面、manifest 712枚）を追加し10/10合格。`motion-baseline-captures` 3/3、`recording-power` 1/1、`next-kit` 6/7（Ask AI 1件を再実行し1/1合格、たまに落ちる）、`C7630693` で `folder-icons-and-source-logos` 3/3・`library-selection-layout` 2/2。`run-quality-checks.sh` 最終は36/36合格（exit 0）、デザイン整合12/12、motion policy 合格。全E2E一括と速さ実測は `Not Run`。
- 境界: 有料AI未使用。実機項目は `Device Pending`、実サービス／実LLM等は `Not Run`。

## 2026-12-30 Memora 1回目「タスクと声」

- `Memora_task_voice_kit.zip` の5ファイルを確認し、`1_動きの直し.patch` を `9ed035b2`、`2_タスクと声.patch` を `d4af7ca3` で適用（`MemoraModel.init` の `knownVoices` 初期化だけコンパイル修正）。`run-task-intake-checks.sh` 56項目、`run-speaker-voice-checks.sh` 合格。最終ビルドは Debug `1798632807591-578BF31B` / Release `1798633137104-C66FFCE7`（成功、warning 2件・エラー0）。
- 画面: 「しばらく動いていない」の「終わった」「消す」は既存 Undo トーストがシート上で操作可能（E2E確認）。Ask AI はキーボード表示中も下部フロストを出し、入力欄の下に答えの文を見せない（Liquid Glass は不変、`qa-ask-jump` 再取得）。`VoiceMemoryView` は `memoraBackButton()`、`RestingTasksView` の説明は `MemoraEmptyNote` に統一。
- 基準画像: 440pt Light/Dark の新規15画面×2＝30枚、既存7画面×2＝14枚を再取得し manifest 742枚。追加・更新44枚を取得画像と照合、`dark_control_contrast.py` 371枚合格、`test_visual_regression.py` 6/6。393/375pt の既存基準は撮り直していない。
- E2E（最終 Debug `578BF31B`、440pt、有料AIなし）: `task-voice.e2e.ts` の5シナリオ合格＋バックアップ検査はテスト側の一時書き出しコピー順を直して1件再実行1/1合格（6/6）。`next-kit` 7/7、`settings-polish` 7/7、`recording-power` 1/1、`cloud-consent` 1/1。バックアップは書き出しパッケージに `KnownVoices` / `.encrypted` / `embeddingData` が無いことを全ファイルで確認し、空DBへの復元で会議・タスクが戻ることも確認。全E2E一括は `Not Run`。
- ホスト検査: 初回 32/38 → 依存スタブ・`TaskTrail` 依存・フロスト契約・画面一覧4行・UI監査 blocker を修正し、最終 `run-quality-checks.sh` は **38/38合格（exit 0）**、`run-native-polish-checks.sh` blocker 0。
- 境界: 本物の声での見分けは `Device Pending`（実機でまだ）。実機・実サービス・有料AIは未使用、実LLM等は `Not Run`。シミュレーターの結果は実機の結果ではない。


## 2026-12-31 Memora 直すリスト（新しい版）

- `Memora_fix_kit.zip` の見本13枚・`memora-live-moments.json` を確認し、`33c051a3` を土台に25項目を指定順（一覧 → 引く向き/選ぶ → ノートの中 → ホーム/サイド → 録音機 → 開く動き/上のバー → 残り）で実装した。既存のタスク分け・声の判断・Liquid Glass・色の面・書体・録音/保存/バックアップ/同意は変えていない。
- 一覧は `NoteListRow` に統一し、日付つき題名・状態の出し分け・要約済みだけの2行プレビュー・指定の灰色と状態の面・最大文字の縦並びを入れた。右スワイプ「選ぶ」/左スワイプ「削除」は Home・すべてのノート・すべてのファイル/未分類・フォルダ内に実装し、まとめて消す時は件数を確認して Undo を出す。人のページと検索結果は共通行と長押し/VoiceOver の「選ぶ」まで。
- 要約前/要約待ち/要約が止まりました/文字起こし前を出し分け、`NoteWaitingStateView` と指定の4つの動く絵を要約・文字起こしの両タブに置いた。Home の予定がない日は4状態と時刻別の5つの絵、質問は `QuestionCard` に統一して1回で送信（同意・拒否・入力中の無効化は既存経路のまま）、ボタンは標準で左右いっぱい。録音機は12状態を指定の絵で実装し、人の概要はその場で開き、宿題の重複を除いて下書きを帯の下に残し、声の記憶は戻る時にシートごと閉じる。
- 見本との違い・境界: (1) 行内の要素間は4ptグリッドに合わせて4pt（見本の2ptより僅かに広い）。(2) 複数ノートをまとめる人の概要は今回の対象外として「直近のノートから」の1件表示のまま。(3) 人のページと検索結果のスワイプ操作は未実装（長押し/VoiceOver の「選ぶ」は可）。(4) 項目20の実機時計/電池の色と項目8の本番 Ask AI を実機で答える間の最下部は `Device Pending`。
- 最終ビルドは Debug `1798653498804-FD5BE0AD` / Release `1798653847693-7E08DCD5`（iOS Simulator、既知の AppIntents metadata と `VoiceClipExporter` の warning 2件、エラー0）。`bitrig preview -platform iOS` 成功。
- ホスト `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-fix-final4-1798655168` は **38/38 スイート合格（exit 0）**。`run-native-polish-checks.sh` は blocker 0（既知の許容 warning を除く）、デザイン整合12/12、モーション方針合格、視覚ガード6/6、ダーク基準400枚合格。
- E2E（最終 Debug、440pt 専用シミュレーター、有料AIなし）: `fix-list.e2e.ts` **6/6**、`next-kit.e2e.ts` **7/7**、`task-voice.e2e.ts` **6/6**、`recording-lifecycle.e2e.ts` **3/3**、`cloud-consent.e2e.ts` **1/1**。バックアップ書き出し/復元は next-kit と task-voice 内で確認。全E2E一括は指示どおり **Not Run**。
- 視覚基準は440pt Light/Darkで新規58枚（ノート一覧4状態・カレンダー4状態・選ぶ・サイドメニュー・タスク空/スクロール・AX一覧/要約前・人の概要・要約前/待ち/停止/文字起こし前・質問カード3か所・録音機12状態）を追加し、既存36枚を撮り直して計94枚を更新（manifest 800枚）。最終取得分を照合し、`test_visual_regression.py` 6/6、`dark_control_contrast.py` 400枚合格。古い375/393ptの全基準と全視覚回帰の一括比較は **Not Run**。
- 実機・実サービスは未使用。実機の時計/電池、本番 Ask AI の最下部、声・触覚・Liquid Glass・VoiceOver 実読み上げ・IME は `Device Pending`、有料AI・実LLM・実アカウント/課金/Office実描画は `Not Run`。


## 2026-12-31 Memora 直しの仕上げ

- `直しの仕上げ.patch`（16ファイル）を `git apply --3way --index` で適用（競合なし）。アプリの型修正は不要で、パッチ適用後に Debug/Release がそのまま成功した。要約停止理由、宿題4件以上の帯/次にすること、日付の厳密な解釈とリネーム時の日付保持、選択行の単一面、ライブラリ/フォルダのスワイプ復帰と開いている行のタップ閉じ、低電池時の接続維持、土曜の翌日予定優先、ボタンなしカードの絵配置、止まるタスク見出しの不透明面と下端ぼかし、状態面の上下余白、`test_sidebar_brand_assets.py` を反映した。
- 最終ビルドは Debug `1798667723915-C5EBE3FB` / Release `1798668967078-C0A827C3`（iOS Simulator、エラー0、既知の warning 2件）。`bitrig preview -platform iOS` 成功。
- `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-finish-1798669559` は **38/38スイート合格（exit 0）**。`test_sidebar_brand_assets.py` は9/9、`test_design_consistency.py` 12/12、`check-motion-policy.py` 合格。
- `tests/fix-list.e2e.ts` に4確認を追加して **7/7合格**（最終 Debug、440pt、有料AIなし）: 宿題4件の帯3つ＋4つめが「次にすること」、停止理由の表示、`1-1 佐藤さん` の日付付与と `04-08_定例` のリネーム後日付保持、ライブラリでの斜めスワイプ復帰と開いている行のタップ閉じ。`task-voice.e2e.ts` は **6/6合格**。ほかのE2Eは指示どおり実行していない。
- 440pt Light/Dark 18枚（`qa-fix-select`, `qa-fix-calendar-next/ended/off`, `qa-fix-tasks-scrolled`, `qa-fix-list-home`, `qa-fix-waiting-stopped`, `qa-meeting-own-tasks-one/three`）を撮り直し、1枚ずつ目視確認した。6の選択行は単一の濃さ、10のボタンなしカードは絵が右下、11のタスク見出しは不透明な面と短い下端ぼかし、`qa-fix-calendar-next` は「明日 10:00」と「準備を見る」になっている。`test_visual_regression.py` 6/6、`dark_control_contrast.py` 400枚合格。
- 実機・有料AI・実サービスは未使用。シミュレーターの結果を実機の結果としては扱わない。

## 2026-12-31 Memora 2回目「要約と使うAI」

- `Memora_summary_ai_kit.zip` の `要約と使うAI.patch`・`使うAIだけ.patch`・`OpenCode Goだけ.patch` と見本22枚を確認。`main` は `9d82f482` で前の「要約と見せ方」が未適用だったため、`要約と使うAI.patch` を `git apply --3way --index` で適用した（競合なし）。`App/OpenCodeGoUsage.swift` を含む新しいファイルがアプリに入っていることもビルドで確認した。
- 組み立てと画面の修正: `NoteContinuationRow` の初回 `.task` が透明な `Group` では動かず「これまで」/続き確認の行が出ない問題を `VStack` 化で修正。`SummaryViewBlock` の長押しメニューを具体ビューへ付け直し、E2E はスクロール慣性が止まってから長押しするようにした。`SummaryViewSamples`/`DebugUIFixturePresenter` にフォルダ「製品」・参加者3人・宿題3件を足して表紙と宿題の行を見本に揃えた。`SampleContent` に確認用ノートのIDを追加。`SummarySceneClassifier` は長い記録で判定の走査が重くならないよう、閾値に届き得ない場面の走査を省き、同じ文の短いキャッシュを追加した（判定式は不変）。
- `Project.json` に `SWIFT_ACTIVE_COMPILATION_CONDITIONS[config=Debug]` を足し、アプリ本体の Debug だけ `MEMORA_ENABLE_CHATGPT_SIGN_IN` を有効にした。Debug ログで `-DMEMORA_ENABLE_CHATGPT_SIGN_IN` 3件、Release ログで0件を確認（Release は「準備中」のまま）。
- ホスト検査の追従: `tools/evaluation/build-native.sh`・`run-meeting-row-staging-checks.py`・`run-meeting-persistence-performance-checks.py`・`run-meeting-archive-checks.py`・`run-summary-presentation-checks.sh`・`run-sample-preview-checks.py` のコンパイル対象に `SummaryPresentation`/`SummaryView`/`SummaryPresentationPrompt`/`Person` などを追加。`tools/evaluation/NativeSummaryServices.swift` の `KeychainStore` に `has` を追加。`tools/checks/dark_control_contrast.py` は絵のギャラリー基準（データの白い棒・タイル）をコントロール検査から除外。`docs/DESIGN_CONSISTENCY.md` に新しい画面を追記。
- 最終ビルドは Debug `1798688404100-45F99615` / Release `1798688782749-E60A55A6`（iOS Simulator、既知の AppIntents metadata と `VoiceClipExporter` の warning 2件、エラー0）。
- ホスト検査: `run-summary-presentation-checks.sh`（27項目・88項目）と `run-ai-connection-checks.sh`（77項目）合格。`run-quality-checks.sh` の最終結果は下の検証記録に記す。`dark_control_contrast.py` 416枚合格、`test_visual_regression.py` 6/6、`test_brand_renewal.py --strict` 合格。
- E2E（最終 Debug `1798688404100-45F99615`、440pt、有料AIなし）: `note-summary.e2e.ts` **5/5**（表紙の1文・決まった3・22:18の顔、全体文の編集と再オープン、絵の長押しと Undo、これまでと前のノート、見せ方を持たない記録）、`ai-connect.e2e.ts` **2/2**（作り物のキー、外へ送らない）、`cloud-consent.e2e.ts` **1/1**、`settings-polish.e2e.ts` **7/7**、`fix-list.e2e.ts` **7/7**、`task-voice.e2e.ts` **6/6**、`summary-adaptive.e2e.ts` はフラグOFFのため明示スキップ、`recording-lifecycle.e2e.ts` **3/3**。バックアップ書き出し/復元のE2Eで、戻したあとの表紙の1文と絵が同じことも確認した。全E2E一括は Not Run。初回に落ちたテストは設定シート待ち・安全入力欄・追加検査の遷移・長押し前の慣性待ちを直して再実行し、アプリ側は `NoteContinuationRow` と `SummaryViewBlock` を修正した。
- 視覚基準: 440pt Light/Dark の新規16画面32枚（ノート上・中・下、これまで、続き確認、絵の4ページ、ai-connect 5画面、AX XXXL 2画面）と既存 `qa-settings-ai`/`qa-ai-settings` 4枚を撮り直し、manifest 832枚。393/375pt の既存基準は今回撮り直していない。
- 実機は未使用。本物のAI要約、OpenCodeのキー（残高とGo）、ChatGPTのログインは未確認（実機・実サービスは Not Run / Device Pending）。シミュレーターの結果を実機の結果としては扱わない。


## 2026-12-31 Memora 3回目「共有と人のページ」

- **パッチ**: `Memora_share_person_kit.zip` の `共有と人のページ.patch` を `git apply --3way --index` で適用（60ファイル、競合なし）。アプリのコンパイル修正は不要で、適用直後の Debug `1798703469661-FC19C284` から成功。手直し後の最終 Debug `1798713664043-671D5587` / Release `1798714540016-F0450A20` は iOS Simulator 向けに成功（既知の AppIntents metadata と `VoiceClipExporter` の warning 2件、エラー0）。`bitrig preview -platform iOS` も成功。
- **PDFと画像の修正**: 表紙の絵が決まったことと同じ題名の時に決定の下へ移され、A4 1枚と1枚画像の表紙から絵が消えていた。`SummaryShare` に `cover` を分けて表紙の絵を保つようにし、PDF・画像の両方で表紙の絵（1月15日→1月22日→未定）が描かれることを確認した。社外の人には「変わったこと」を選ぶまで表紙の絵を出さない。短いノートは A4 1枚、長いノートは `DocumentPDFRenderer` の複数ページへ字を小さくせずに切り替わることを `note-share-long-fixture`（14決めごと・8質問・8話題）で確認し、3ページPDFの全内容が切れずに出ることをスクリーンショットで見た。
- **共有シート**: 長い文面を最後まで読めるよう下にスクロール余白を足し、編集欄は文面全体を保つ。社外の人で理由・自分のメモ・表紙の1文・時間/参加者を出さないこと、文面の修正がコピーに使われ、選び直しで確認が出ることを実UIで確認。ダークのスイッチのトラックが白く見えていたため `MemoraPalette.switchOn` を明示し、暗所コントラスト検査を通した。テストは一括クリアの120文字上限を避け、実際の全選択・ペーストで置換する（`replaceEditorWithPaste`）。
- **人のページ**: 表紙の顔タップから人のページを開き、概要（元ノートを開ける）、二人の間で残っていること、よく話すこと（3件）、大事にしていること、自分のメモ、一緒に出たノートを確認。フィクスチャに `製品の担当` と「試す5人を選ぶ」の佐藤さんへの担当関係を足し、見本どおり4件の約束と3つの話題が出るようにした。メモの編集中はキーボードでルートの作曲欄が隠れ、インラインの「完了」で保存・再起動後も残ることを確認した（キーボードのツールバーがメモ欄を覆っていたため、インラインの完了ボタンに変更）。
- **表紙を追うバー**: `memoraTracksCover` を、高さを `Binding` で読み直す `MemoraCoverTracker` に変更し、`MemoraCoverBarModifier` の分岐をやめて同一の view identity を保った。これで表紙が画面から消えた時に、ページが先頭へ戻らず、ナビの題名と濃い文字に切り替わる（`note: the bar turns back...` 合格、`qa-note-summary-middle` の白い文字の残りを解消）。
- **35枚の絵**: `tests/share-person-baseline-captures.e2e.ts` の `picture captures` で4ページを下へスクロールし、35枚すべてを白地とフォルダ色の両方で下側まで確認した。新たな切れ・重なりは無く、絵そのものの追加修正は0枚。確認画像12枚を `docs/native-polish/summary-views/` に保存した。AX XXXL ではキットの2回目修正どおり矢印の後で改行される。
- **見本との違い**:
  - B1/B2: フィクスチャのノートに自分のメモが無く、`notMentioned` の質問も無いため「自分のメモ」「教えていただきたいこと」の行は出ない（データがある場合の文言とロジックは `SummaryShareChecks` 220項目で確認）。
  - B1/B6: B1 は日付の矢印を決定の下に置いているが、B6 の表紙の絵と両立させるため、表紙の絵は表紙に残し、決定には理由・条件だけを置いた。
  - B3/B4: 日付は画面確認用の固定日 `11/20(金)`（見本は `12/30(水)`）。話題3枚は同じフォルダ「製品」の色を使う（同じフォルダは同じ色の規則を優先）。メモは初期状態では空（編集と再起動後の保持を E2E で確認）。概要を開いた状態は E2E で確認し、画像基準は作っていない。
  - B6: 1枚PDFは見本のような個別フッターを付けず、長い場合の既存PDFだけが `Memora x/y` フッターを持つ。表紙の日付は `11/20(金)` と時間・参加者に短縮し、画像カードは絵を文の下に置く（見本は横）。いずれもキットの実装を維持した差。
- **基準画像**: 440pt Light/Dark で共有・人のページの9画面×2＝18枚を追加し、note summary 中間/下・これまで・続き確認・AX2画面×2＝12枚、`qa-settings-ai`/`qa-ai-settings`・AI接続4画面・`qa-api-key` を撮り直した。manifest は 832→**850枚**。取得した440ptの52枚は比較で全合格（他は今回撮っていない既存基準で未取得、375/393pt は未実行）。ダーク基準425枚は `dark_control_contrast.py` 全合格。
- **ホスト検査**: `run-summary-share-checks.sh` **220項目合格**、`run-person-page-checks.sh` **18項目合格**、`run-person-privacy-checks.sh` 合格、`run-backup-restore-checks.sh` 合格（`BackupRestoreChecks` に人のメモ・直した話題名・消した話題の保存/復元検証を追加）。最初の `run-quality-checks.sh` は40/42で、`design-refresh` の raw padding（`NoteShareSheet` / `PersonMemoCard`）と `next-generation` の固定文字サイズ監査（共有PDF/画像の書き出し面 `NoteShareRenderer`）が失敗。トークン化と書き出し面の承認例外の記録で直し、`run-native-polish-checks.sh` と単独の `run-design-refresh-checks.sh` は合格。最終の `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-share-final3` は **42/42スイート合格（exit 0）**。
- **E2E（440pt専用シミュレーター、有料AIなし、全体一括は Not Run）**: `share-person.e2e.ts` **6/6**（新規5＋長いノートの複数ページPDF1）、`note-summary.e2e.ts` **5/5**、`fix-list.e2e.ts` **7/7**、`ai-connect.e2e.ts` **2/2**、`recording-lifecycle.e2e.ts` **3/3**、`cloud-consent.e2e.ts` **1/1**。`share-person-baseline-captures` 3/3、`note-summary-baseline-captures` 4/4。途中の失敗: 共有の「直した文」は一括クリア上限で後半が残った（全選択→ペーストへテストを修正）、人のメモはキーボードのツールバーが覆った（インライン完了へ変更）、表紙バーは view identity の再生成で先頭へ戻った（上記修正）、`visual-regression-added` は参加者ボタンが Menu の pop-up-button になったため同テストの role を合わせ、最終ビルドで再実行して **1/1合格**した。全E2E一括は **Not Run**。
- **未確認（Device Pending / Not Run）**: 実機のキーボードと共有先（メール/メッセージは未送信）、実機でのPDF受け取り側表示、実機のLiquid Glass・VoiceOver実読み上げ・触覚、有料AI・実LLM・実アカウント・課金は未確認。シミュレーターの結果は実機の結果ではない。`qa-api-key` は既存基準と一致したため更新なし。

## 2027-01-01 Memora 3回目の直し

- **パッチ**: `Memora_fix_kit.zip` の `3回目の直し.patch`（見本 `C1_送る.png`・`C2_人のページ.png`・`C3_人のページ_ダーク.png` を確認）を `git apply --3way --index` で適用（52ファイル、競合なし）。適用直後の Debug `1798718961360-7E1BD536` からビルド成功。
- **手直し**: `MemoraModel.isKnowledgeLoaded` / `knowledgeLoadFailed` の `@ObservationIgnored` を外し、人のページが知識読み込み後に更新されて「本人の発言 7」まで出るようにした。メモの「完了」は見出し行（自分のメモ）の右へ移し、編集中も見出しに重ならずタップで閉じて保存できるようにした（`PersonDetailView` / `PersonMemoCard`）。
- **ビルド**: 最終 Debug `1798726663233-DE910D17` / Release `1798728460027-FCCAD008`（iOS Simulator、エラー0、既知の AppIntents metadata と VoiceClipExporter warning 2件）。Release バイナリに `MEMORA_UI_PREVIEW` なし。`bitrig preview -platform iOS` はハーネス再起動後のセッションで `bitrig only works in agent sessions that Bitrig starts` となり Blocked（ビルドとシミュレーター確認は完了）。
- **ホスト**: `run-summary-share-checks.sh` **225項目**、`run-person-page-checks.sh` **18項目**、`run-person-privacy-checks.sh` 合格。`run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-fix3-final` は **42/42スイート合格（exit 0）**。`run-native-polish-checks.sh` は blocker 0（UI warning 43・layout warning 58）、`run-leak-scan.sh` は漏えいなし、`dark_control_contrast.py` は425枚合格、更新した24枚のサブセット比較は **24/24合格**。
- **E2E（最終 Debug `DE910D17`、440pt専用シミュレーター、有料AIなし、全体一括 Not Run）**: `note-summary` **5/5**、`summary-one-tap` **1/1**、`cloud-consent` **1/1**（拒否時は送信しない）、`recording-lifecycle` **3/3**、`task-voice --grep "backup export contains no known voice features"` **1/1**（書き出しと復元後の表紙文・絵を確認）。`share-person` は初回5/6で、人のページの入力欄 locator を `ai.composer.input` に合わせて修正し、人のページ **1/1** を `BA858C63` と最終 `DE910D17` で確認（他の5件は同共有コードの `BA858C63` で合格、最終ビルドでの一括再実行はしていない）。`visual-regression --grep "empty and populated review surfaces"` **1/1**（ライブラリ語尾の折りたたみ含む）、`visual-regression-added --grep "illustration empty states"` **1/1**、`motion-baseline-captures --grep "motion settings notifications"` **1/1**。
- **失敗として記録（2回失敗・未修正）**: `folder-overview` は1件目合格、2件目は同じアサーション（`folder.workspace.navTitle`）で2回失敗。`root-tab-navigation --grep "collapsed footer hides tabs"` も2回失敗。どちらもこのシミュレーターでは画面表示後の最初の `screen.swipe` が無視され、2回目のスワイプでスクロール・折りたたみ・題名表示が動くことを一時プローブで確認した。手動相当では Home・Library・Tasks のタブ行が2回目のスワイプで折りたたまれ（タブと追加メニューが非表示）、Library は `visual-regression` の4回スワイプでも合格している。指示の2回失敗ルールに従いアプリ・アサーションは変更していない。`visual-regression --grep "journal, work, research and settings references"` は時刻依存のカレンダー見本が古く途中で止まるため完了せず、調査結果画面は一時プローブで確認した（プローブはコミット前に削除）。
- **画面確認**: 人のページ最下部は `一緒のノートで決まったこと 5`・`本人の発言 7` までスクロールでき、質問欄が切れずに見える。ノートの引用から開いた画面（製品会議・22:18）と調査結果「調べたこと」も最下部までスクロールして質問欄が画面内に完全表示されることを Light/Dark で確認。メモ編集中の「完了」は「自分のメモ」の見出し行に収まり、重ならずタップで閉じる。440pt Light/Dark の取得画像は `.e2e/fix3-share-captures`（送る・PDF・画像）、`.e2e/fix3-person-captures-retry`（人のページ上中下・話題）、`.e2e/fix3-note-captures`（ノート要約・見せ方・AI設定・続き確認）、`.e2e/fix3-visual-core2`（人の一覧）、`.e2e/fix3-visual-empty`（絵の空状態）、`.e2e/fix3-notifications` に保持。
- **基準画像**: 440pt Light/Dark の12画面24枚（`qa-share-files-pdf/image`、`qa-person-page-top/middle/bottom`、`qa-note-summary-middle`、`qa-note-continuation-question`、`qa-people`、`qa-illustration-gone/easel`、`qa-settings-notifications`、`qa-library-list`）だけを目視確認後に更新。manifest は850枚のまま。古い既存基準の大規模な差分は今回の対象外として更新していない。
- **未確認（Device Pending / Not Run）**: 実機でのキーボード・VoiceOver読み上げ・Liquid Glass・触覚・スクロール折りたたみ、実機の共有先（メール/メッセージは未送信）と受け取り側でのPDF/画像表示、有料AI・実LLM・実アカウント・課金・実サービスは未確認。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora 4回目「まとめて直す」

- `まとめて直す.patch` と見本5枚を確認し、0→1→2→3の順で `git apply --3way --index` により適用した（`6869157d`、0〜2と3-1を同梱）。`MemoraModel+DailyNotices` のクロージャ型1箇所をコンパイル修正し、機能は削除していない。通知・録音中の文字起こし・メモの外部送信は既定OFFのまま。最終 Debug `1798755353357-454D66E0` / Release `1798758531839-8CA94CB7` が成功（iOS Simulator、既知 warning 3件、エラー0）。`bitrig preview -platform iOS` は成功（Debug、既知 warning 3件）。
- フェーズ3-2: `OpenAITranscriptionModel.swift` で `gpt-transcribe` を有効、`whisper-1` は1切替の裏に保持。公式ドキュメントでファイル25MB・対応形式・`{text, languages:[{code}]}`・時刻/`verbose_json`なし・`keywords[]`の禁止文字・`languages[]`と`language`の併用不可・旧モデル2027-02-26終了を確認し、声の切れ目で最大20秒の窓、最大3並列、全窓成功必須、窓ごとの同意/許可確認、`CloudTranscriptDecoder.gptTranscribe` 新レスポンス形、`TranscriptionService` の無音トリマー除外を実装した（`20519035`）。`run-cloud-transcript-checks.sh` 合格。実API・課金は `Not Run`。
- フェーズ3-3: 見た目・挙動を変えず6ファイルを1つずつ分割（すべて700行以内、`MemoraModel.swift`/`SelfChecks` は未分割）。HomeView `044d14e4`、LibraryView `cba2c37d`、SpaceDetailView `fa556ad0`、AIComposerBar `5103121c`、MeetingDetailView `d181c2b0`（検索を閉じる crash の安全な Binding 修正を含む）、MemoraModel+AI `d28c05de`。分割前後の440pt比較は主要画面差分0、AskAI/Composer は微小差0.002以下。検査は論理ソースを読むよう更新し、アサーションは変えていない。VAD検証と検査ハーネス追従は `648601b2` に記録。
- 検証: `run-design-refresh-checks.sh` 合格、リストのホスト検査と `run-presentation-checks.sh` 65/65 合格、最終 `run-quality-checks.sh --output-dir /private/tmp/opencode/quality-matome-final3` は **42/42スイート合格（exit 0）**。E2E は `note-summary` 5/5、`cloud-consent` 1/1、`recording-lifecycle` 3/3、`task-voice` のバックアップ1/1、`fix-list --grep "sidebar symbol"` 1/1、`recording-power` 1/1。`folder-overview` 2件目は同じ `folder.workspace.navTitle` で2回失敗したため未修正のまま記録。XLarge100 の最初の資料本文検索は 11,144.5 ms（前回 11,854.4 ms、約12秒）、フォルダ検索 116.7 ms。実機の声・触覚・Liquid Glass・VoiceOver・IME・発熱/電池・`gpt-transcribe` 実ネットワーク・実カレンダー通知・有料AIは `Device Pending` / `Not Run`。シミュレーターの結果は実機の結果ではない。

## 2027-01-01 Memora 4回目の直し（小さい直し1つ）

- `4回目の直し.patch` を `git apply --3way --index` で適用。OpenAI文字起こしは通常 `whisper-1`、設定オンのみ `gpt-transcribe`、2027-02-20から全員 `gpt-transcribe`。0.5秒の間優先の20秒分割、静かな所での分割、429/5xx/通信失敗のみ3回再試行（毎回許可確認）、400/401/404は即失敗、確定先頭からの進捗（「48分のうち30分」と文）、全窓成功必須（部分保存なし）。設定に「新しい文字起こしをためす」と終了日の注記を追加。
- フォルダの最初のスワイプが効かない原因は `MemoraSwipeRow` の SwiftUI `DragGesture` が縦スクロールを奪っていたアプリ側。`App/MemoraHorizontalSwipeGesture.swift` の横専用 `UIPanGestureRecognizer` に置き換えた。`folder-overview` 2件目は修正ビルドで合格、最終ビルドは必須E2E 7/7と `fix-list` 横スワイプ1/1合格。
- 検査: `run-cloud-transcript-checks.sh`・`run-audio-intelligence-checks.sh`・`run-design-refresh-checks.sh` 合格、`run-quality-checks.sh` 42/42合格（`/private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-naoshi4-final`）。有料AI・実API・実機は `Not Run` / `Device Pending`。

## 2027-01-01 Memora クラウド文字起こしの削除

- `origin` と `github` の `main` を `aaeecaa355837822a22b89ac49b335f7a8ba0892` に揃えた。クラウド文字起こし（OpenAI/Deepgram 送信、`gpt-transcribe`/`whisper-1` 切替、文字起こし用キー画面、同意項目、専用検査）を削除し、`CloudTranscriptionRetirement` で旧「いつもクラウド」を端末内へ移行して `transcription.openAI`/`transcription.deepgram` キーを削除。要約・Ask AI の OpenAI とキー、話者分け、既存文字起こし、バックアップ復元は維持。
- 検証: Debug `1798774470582-B023FEE8` / Release `1798776852313-DB8B9AE0`、`run-quality-checks.sh` は **42/42スイート合格（exit 0）**（`/private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-naoshi4-remove-cloud-final2`）。E2E は `folder-overview` 2件目 1/1、`fix-list` 横スワイプ 1/1、`cloud-consent` 1/1、`ai-connect` 2/2。4画面の縦1回・横選ぶ/削除、旧ビルドからの移行（端末内経路開始・音声保持）を一時プローブで確認。実機の端末内文字起こし完了・実API・有料AIは `Device Pending` / `Not Run`。

## 2027-01-01 Memora 同期準備（段階1〜3）

- **段階1 台帳**: `record_ledger` を追加し、`RecordStore` の保存トランザクション内で前回との差分から `updated_at` / `deleted_at` を更新するようにした（`67d7591f`）。内容が同じ保存・並べ替えでは更新せず、ゴミ箱移動は完全削除にしない。既存記録は記録自身の日時で移行する。
- **段階2 1件ごとの保存**: `RecordRowArchive` と `RecordStore+RecordArchives` で、タスク・フォルダ・人物・ジャーナル・資料・文書・フォルダ内チャットを会議と同じ「1件ごとの行文書＋表示順 manifest＋旧データ退避」に移行した。`MemoraModel.init` はアーカイブ優先で読み、旧配列は起動時にバックグラウンドで移行する。途中失敗は旧データを残して次回再試行し、読めない旧データや壊れたアーカイブを空で上書きしない。複数種類の変更は行・manifest・台帳を1トランザクションで確定する。会議の保存形式とバックアップ形式は変えていない。
- **段階3 文書**: `docs/SYNC_CONTRACT.md` に記録の種類・ID・保存形式・日時と削除・ファイル名・端末外へ出さない項目（位置情報、`contactIdentifier`、`calendarEventID`/`calendarSeriesID`、健康データ、APIキー）を整理し、`docs/ARCHITECTURE.md` の保存説明を実装に合わせた。
- **検証**: 詳細は `docs/QUALITY_TESTING.md`。新しい `run-record-ledger-checks.sh` と `run-record-collection-archive-checks.sh` を追加し、既存の `run-meeting-archive-checks.py`、`run-meeting-row-staging-checks.py`、`run-async-persistence-checks.py`、`run-local-store-checks.py`、`run-backup-restore-checks.sh` を通した。Debug/Release ビルドとシミュレーター確認の結果は同文書に記録する。実機・実同期（CloudKit 等）は未実装・未確認。
