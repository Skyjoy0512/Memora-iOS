# Design review

Date: 2026-12-14
Reviewer: OpenCode (DeepSeek V4.1 Flash 1017) with the Memora design skill.

2026-12-16 follow-up: [Native Experience & Repository Consolidation](NATIVE_EXPERIENCE_CONSOLIDATION_2026_12_16.md).
The canonical quality standard is now [`../NATIVE_QUALITY.md`](../NATIVE_QUALITY.md).

## Priority screens

### Home

Purpose: what is coming up and the minutes already left behind. The calendar
invitation, sample notice, and minute rows are distinct. It is not a dashboard.

- Kept the native inline title, the calendar card, the sample notice, and the
  reading rows.
- The AX XXXL calendar card now stacks its action below the title instead of
  clipping 「連携する」. The date tile is a fixed 42 pt object.
- The section heading stacks the sort label at AX.
- The floating composer still covers the bottom of the scrolling list; the last
  item can scroll above it. No extra card or hero was added.

Evidence: `after/home-375.png`, `after/home-440.png`,
`after/home-ax-dark-375.png`.

### Library

Purpose: find a folder or file and open it. It is a folder browser, not a
project dashboard.

- Kept the folder list, other views, search, selection, and the composer.
- No new segment or card was added. The folder row's knowledge line now says
  「決定事項と未解決 / 決定1件・確認待ち7件」.
- The sidebar account row is the only new visual; it removes a competing CTA.

Evidence: `after/library-375.png`, `after/library-440.png`,
`after/folder-375.png`.

### Ask AI

Purpose: ask across records and act on the answer. The answer is the content,
not the AI.

- The knowledge suggestion uses a history glyph, not a brain.
- The empty state keeps the static faint mark and the suggestions. At AX, only
  two suggestions show and the gap is fixed so no row is half-hidden.
- The composer, model sheet, attachment sheet, citations, and streaming surface
  were not restructured.

Evidence: `after/askai-375.png`, `after/askai-ax-dark-375.png`.

### Record detail, note and transcript

Purpose: read the summary, transcript and evidence; edit where it is read.

- The floating 「AIに編集を指示」 capsule covered the summary and transcript text.
  It is now a pencil action in the record toolbar. It is shown only for the
  summary (when editable) and notes, never for the transcript.
- The notes tab no longer repeats a body heading 「ノート」 below the tab label.
- The reading surface is unobstructed; the composer remains the only floating
  control.
- The AI edit composer still opens from the pencil and returns to the same
  record; cancel restores the composer.

Evidence: `after/record-375.png`, `after/note-375.png`,
`after/transcript-375.png`, `after/summary-375.png`.

### Marketplace

- The top leading glass held both an X and a hamburger. Only the X remains;
  the sidebar is one action away after closing, and the header no longer asks
  the person to choose between two navigation controls.
- The connector rows, official logos, plus actions and bottom search are
  unchanged.

Evidence: `after/marketplace-375.png`.

### Tasks

- The incomplete/completed picker, filter menu, plus action, completion circle
  and task rows are native and readable. No layout change.
- The completion circle is an independent 44 pt control; the text opens editing.

Evidence: `after/tasks-375.png`.

### Journal archive

- Rows now show a chevron and an accessibility hint, so the stored entry reads
  as openable rather than static text.
- The settings footer and archive explanation no longer narrate that the tab
  was removed; they state what is readable, what ended, and that the data is
  kept and backed up.

Evidence: `after/journal-archive-375.png`, `after/journal-settings-375.png`.

### Documents and People

- Documents is a native list: title, kind/date/folder metadata, optional
  preview, chevron. No cards or extra explanation.
- People is a native list: initial avatar, name, record count and latest date.
  The add and search actions are in the toolbar. No redesign was needed.

Evidence: `after/documents-375.png`, `after/people-375.png`.

### Auth

- The local continue capsule, Apple button, blocked Google button, legal links
  and close control remain readable. No new provider is implied.

Evidence: `after/auth-375.png`.

### Record detail and note

Purpose: read the summary, transcript, and evidence; edit where it is read.

- No visual change in this pass. Existing reading width, line spacing, and
  inline editing are preserved.
- AX and VoiceOver for this surface are Not Run.

### 2026-12-31 要約と使うAI

- 画面: 記録の表紙・本文（`NoteCoverSummary`、`MeetingDetailView`、`SummaryViewBlock`、`NoteThreadView`、`NoteContinuationRow`）、絵35種（`SummaryView*`）、宿題の行（`MeetingTaskSummaryRow`、`MeetingTasksSection`）、使うAI（`AISettingsView`、`AIAdvancedSettingsView`、`AIKeyConnectSheet`、`AIKeyConnectedView`）。
- 目的と順番: 表紙は1文を主役にし、2行目は日時・長さ・フォルダ、右の顔から参加者編集。本文はチップ→自分の宿題の黒い帯→全体文→これまで/続き確認→一覧→話したこと→出てきた数と日。宿題の見出しは「次にすること」のまま、ほかの人の宿題は顔、期限は右。話したことは始まりの時刻だけ、行は顔のあとに名前も残す。使うAIは「つなぐ」「選ぶ」「くわしい設定」の順。
- 絵: 形・色・位置で意味を伝え、今は明るく大きく、前は薄く小さく取り消し線。色だけに頼らない。大きい文字では絵の代わりに文章を出し、動きは開いた時の1回だけで Reduce Motion では止める。根拠のない絵は出さず、外した時は Undo で戻せる。
- 修正: `NoteContinuationRow` を透明な `Group` から `VStack` に変え、初回の `.task` が動かず「これまで」/続き確認の行が出ない問題を直した。`SummaryViewBlock` の長押しメニューを具体ビューに付け直し、E2E はスクロールの慣性が止まってから長押しするようにした。`SummaryViewSamples`/`DebugUIFixturePresenter` にフォルダ「製品」、参加者3人、宿題3件を足し、見本の表紙と宿題の行に揃えた。`SummarySceneClassifier` は長文で判定のための走査が重くならないよう、閾値に届き得ない場面の走査を省き、同じ文の短いキャッシュを足した（判定式は変えていない）。
- 見本と違ってよい所: 2行目は名前の代わりにフォルダ名（名前は右の顔から）、「宿題」の見出しは「次にすること」、話したことは始まりの時刻だけ、行は顔のあとに名前、ペーストは標準のボタン、2_/4_は絵の形の参考、表紙は `fitsCover` の絵だけ。`ai-connected-fixture` は Debug 用の `openCode` 接続で、見本 A6 の文と数字は例。Debug では ChatGPT でログイン行が有効、Release では準備中。
- 確認: 440pt Light/Dark で製品会議の上・中・下、これまで、続きかを聞く行、絵の4ページ、使うAI、ai-connect の5画面、AX XXXL の製品会議の上と changes を確認し、基準を832枚に更新した（新規16画面32枚、既存 `qa-settings-ai`/`qa-ai-settings` 4枚）。絵の長い言葉・10人の顔・比べる表・暦は描画コードとスクロール確認で切れなし。393/375pt の既存基準は今回撮り直していない。実機 VoiceOver の読み上げ、触覚、Liquid Glass、IME、本物の AI 要約・OpenCode のキー（残高/Go）・ChatGPT のログインは未確認。

### Knowledge

Purpose: see what was decided, what is unresolved, and the evidence.

- The abstract 「知識」 heading became 「決定事項と未解決」.
- The brain glyph became a checklist; the change-history suggestion uses a
  history glyph.
- Row metadata no longer says both 「確認待ち」 and 「要確認」. A disputed item
  says 「要確認」; an ordinary unreviewed item says 「未確認」; a confirmed item
  says 「確認済み」.
- The detail title is the item kind, so the kind is not repeated in a section
  header.
- Evidence rows, audio citations, status, and review state remain.

Evidence: `after/knowledge-375.png`.

### Bridge

Purpose: connect a Mac-side agent, then see what is shared and what can run.

- Pairing: QR is the primary action; manual fields are behind a disclosure.
- Connected: 接続先 / 状態 / 最終接続 / 共有データ / 最終同期, with URL and
  version under 接続情報.
- Offline: `未確認` or `応答なし`, a plain explanation, and a statement that
  local records remain.
- 「エージェントとモデル」 shows the registered count when capabilities are
  unavailable, instead of a misleading 0.
- Security text remains: certificate pinning, short-lived code, no HTTP.

Evidence: `after/bridge-pairing-393.png`,
`after/bridge-connected-offline-375.png`,
`after/bridge-sharing-on-375.png`, `after/bridge-sharing-off-375.png`.
Sharing off keeps a visible 削除待ち state, the offline caveat and the retry;
it never claims the Mac copy is physically erased.

### Settings

Purpose: find a setting, native Form rows, no implementation console.

- Root duplicate 「アカウント / アカウント」 became 「アカウント /
  サインインと同期」.
- The sidebar footer now leads to Settings with a full-row target.
- 「0件オン」 and 「BYOKのみ」 were replaced with 「オン・0件」 and 「未設定」.
- The settings topic list and native Form sections are unchanged.

Evidence: `after/settings-375.png`.

### Marketplace

- Detail screens use the native back control when pushed; the custom close
  remains for the sheet presentation.
- No card grid or AI-SaaS template was introduced.

## Cross-screen findings

| Finding | Severity | Action |
|---|---|---|
| Brain icon for decisions/memory | Warning | Replaced with checklist/history/note |
| Abstract 「知識」 heading | Warning | Replaced with concrete wording |
| Sidebar CTA competing with Settings | Blocker for IA | Removed; Ask AI header keeps new chat |
| Offline Bridge showed 「確認中…」 forever | Blocker (false state) | Added explicit offline state |
| Fixed UI text at AX | Blocker (a11y) | `memoraFont`/text styles; tile exception |
| Clipped calendar CTA at AX | Blocker | Vertical layout at accessibility sizes |
| Hidden back on pushed screens | Blocker (gesture) | Conditional/system back |
| Half-hidden third suggestion at AX | Warning | Two suggestions at AX |
| Task board / journal plain VStack | Warning | Changed to lazy stacks |
| Floating AI edit capsule covered reading text | Blocker | Moved to the record toolbar |
| Duplicate 「ノート」 heading | Warning | Removed |
| Marketplace had X and hamburger together | Warning | X only |
| Journal archive rows had no open affordance | Warning | Chevron + hint |
| Library folder title squeezed at AX | Blocker | Cover above text at AX |
| Home folder metadata truncated at AX | Warning | Wraps at AX |

## Protected and unchanged

- Monochrome symbol, wordmark, app icon, and palette.
- Three tabs and the Liquid Glass lens.
- Recording start/stop, live meter, and sheet.
- Ask AI composer, model/attachment sheets, citations, streaming.
- Approved Figma sheet geometry.
- Knowledge/evidence model and access policy.
- Bridge TLS, token, sharing, MCP boundaries.

## 2026-12-19 Autonomous QA follow-up

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill.

- Capture sheet action buttons had lost explicit accessible labels/hints after
  the sheet redesign; VoiceOver read title and subtitle as one long button name
  and existing accessible-name journeys broke. Restored
  `.accessibilityLabel(action.title)` and
  `.accessibilityHint(action.subtitle ?? "")`; visual layout is unchanged.
  Verified with `tests/capture-menu-layout.e2e.ts` and the built-in simulator.
- Ask AI new-chat suggestion rows could take taps or VoiceOver focus while still
  transparent. Added `allowsHitTesting(isRevealed)` and
  `accessibilityHidden(!isRevealed)`; normal-motion reveal frames show the rows
  arriving from the bottom upward, Reduce Motion reveals immediately, and the
  Ask AI suggestion E2E passed.
- `MeetingTranscriptContent` now gets its playback index from
  `TranscriptActiveSegmentIndexCache`, which compares segment ids/timestamps
  (including NaN bit patterns) and rebuilds only on change. Host checks cover
  reuse, speaker/text edits, timestamp/id/reorder/remove/append and disabled
  mutation with no stale active segment.
- Status-bar/transparency audit: scrolled Home, record detail summary and
  transcript, Tasks, Documents, People, Marketplace, Settings and dark detail
  captures show navigation material continuous through the status bar with no
  text overlap or unreadable contrast. The 375/393/440 pt Light/Dark visual
  baselines cover the primary empty Library, Ask AI and Settings surfaces. No
  visual change was required.
- E2E sync: Skip uses the semantic control with a retry; unpinned detail tabs
  scroll back into view at accessibility sizes; archive checks use
  `readMeetings`; sample/archive flows navigate the current folder browser and
  Home timeline. `summary-polish` now writes through `writeMeetings`, and
  `summary-recovery` taps the readable stored row after relaunch (the draft is
  restored when the editor opens), matching the archive and readable-transcript
  behavior. The existing E2E suite now runs on a dedicated Xcode simulator
  with the Bitrig-built app. Native document-picker cancellation was verified
  manually in the built-in simulator after the XCTest driver detached on close;
  `capture-audio-picker.e2e.ts` remains Blocked there after two attempts
  (empty 3-node AX scene, then an `app.open()` reattach that exposed only a
  partial tree and a microphone alert) and is not counted as a pass.
- QA tooling found during the actual Standard run: `run-qa-mode.py` now parses
  the Bitrig JSON block with `raw_decode` (it had rejected valid output that
  appended log lines after the JSON), and the visual manifest ignores the
  OS-drawn bottom home-indicator strip (440/393) without changing baselines.
  Standard exited 0 with 8 Verified / 0 Failed / 0 Blocked / 1 Device Pending;
  all 11 Full-mode E2E files (28 tests) plus the Quick smoke passed on the
  final Debug build. A monolithic `--mode full` run then exited 0 with
  11 Verified / 0 Failed / 0 Blocked / 1 Device Pending: 12/12 host suites,
  Debug and Release simulator builds, Quick smoke 1 + Full E2E 28 tests,
  18/18 visual baselines across 375/393/440 pt and a clean leak scan.
- Remaining: physical-device checks (recording/Audio Session, Bluetooth, Live
  Activity, haptics, Face ID, thermal/battery/GPU/FPS, on-device transcription),
  real VoiceOver speech/IME, and real external services are `Device Pending` or
  `Not Run`; no paid API or model calls were used.

## 2026-12-19/20 Pre-release QA follow-up

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill.

- Visual regression expanded from 3 empty surfaces / 18 baselines to 16
  surfaces / 96 reviewed baselines (375/393/440 pt × Light/Dark):
  Library empty and populated, folder detail, meeting summary, transcript,
  notes, search results, tasks, documents, people, marketplace, auth screen,
  Ask History and capture menu. Captures use real navigation and the explicit
  DEBUG screen-review sample set. Sample dates are fixed to 2026-11-20 so the
  review surfaces do not change with today's calendar; no visual hierarchy or
  copy changed. All 96 captured surfaces were inspected at each width; no
  clipped text, unintentional truncation, overlapping chrome or unreadable
  contrast was found. Dynamic states (live recording, streaming, keyboard,
  processing failures) remain covered by interaction E2E and manual QA rather
  than pixel baselines.
- **Fixed P1 UX**: opening sign-in from Settings (`showsClose: false`) hid both
  the close X and the local 「このiPhoneで続ける」 control, leaving swipe-down as
  the only exit. `AuthView` now always shows the on-device continuation control;
  `screen-polish`'s old copy expectation is stale, the current flow and the
  visual baselines cover visibility and dismissal, and the presentation check
  guards the overlay contract.
- Release hygiene (no visual change): DEBUG screen-review sample injection and
  debug reset helpers are excluded from Release-active code; the new
  `release-readiness` host suite scans Release-active Swift and configuration.
- Tooling: auto QA mode now resolves changes from explicit base / last verified
  / CI / parent and promotes high-risk production edits; visual comparison fails
  closed when a width is missing; one XCTest runner-preparation timeout is
  retried and recorded without retrying assertion failures.

## 2026-12-20 App logo update to the new monochrome marks

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill, following the user's request to apply the new logo from
Figma `Work_v2` to the app itself as well.

- **Scope**: `MemoraSymbol` now draws the supplied full 552×120 mark (six bars
  in three pairs + circle) and compact 264×120 mark (two bars + circle); the
  old 428×160 circle-plus-two-bars geometry is gone from production code,
  assets and the widget. `MemoraBrandTokens` uses the 4.6:1 full and 2.2:1
  compact ratios, 176pt full Ask AI empty state, 28pt compact inline/thinking,
  184pt full launch/auth, 40pt compact calendar badge and 60% compact app-icon
  occupancy.
- **Assets**: AppIcon light is white field with black compact mark at 60%;
  dark is black field with white mark at 60% (`MemoraCurrentAppIcon` and the
  DEBUG occupancy comparison icons follow). Launch screen `MemoraSymbol`
  rasters are transparent full marks at 184×40 pt (1x/2x/3x, light/dark).
  `MemoraWidgetSymbol` is the compact mark in a 264×120 viewBox. The splash
  timeline opens the circle and reveals the three bar pairs from left to right,
  with the same curves, Reduce Motion fallback and hand-off timing.
- **Screens reviewed**: Visually reviewed Ask AI empty state full mark (176pt,
  light/dark), auth full white mark above the wordmark (184pt, light/dark) and
  Ask History answer action bar compact mark (28pt, light/dark) in simulator
  captures at 375/393/440 pt. Calendar badge, thinking indicator, widget mark
  and splash geometry were verified by code/test parity and launch/splash
  checks; their app-icon artwork and launch rasters were inspected in both
  appearances. No new cards, copy, navigation or glass treatment were added;
  only the brand mark changed.
- **Visual baselines**: 18 reviewed baseline PNGs were replaced with verified
  captures of the new mark for `qa-ask-empty`, `qa-auth` and `qa-ask-history`
  at 375/393/440 pt × Light/Dark (`tools/checks/fixtures/visual-baselines`).
  Before replacement `visual_regression.py compare` showed only the expected
  logo diffs (12 over-threshold on Ask AI empty/auth; the small compact action
  mark diffs on Ask History were 237–243 px and below threshold, updated for
  accuracy). After review and replacement, 96/96 baselines passed.
- **Evidence**:
  - `python3 -B tools/checks/test_sidebar_brand_assets.py` — 9/9 passed
  - `python3 -B tools/checks/test_brand_lab_assets.py` — 8/8 passed
  - `python3 -B tools/checks/test_design_tokens.py` — 5/5 passed
  - `bash tools/checks/run-splash-timeline-checks.sh` — passed
  - `bash tools/checks/run-native-polish-checks.sh` — passed, 0 blockers
    (UI detector 101 findings / 26 warnings accepted as existing exceptions;
    copy 0 blockers/0 warnings; responsive 0 blockers/9 warnings; generation
    18 fixture cases, 0 failures)
  - `bash tools/checks/run-quality-checks.sh --output-dir <external>` — 14/14
    host suites passed (`live-feature`, `summary-planning`,
    `summary-evaluation`, `next-generation`, `design-refresh`,
    `background-summary`, `summary-reliability`, `adaptive-summary`,
    `adaptive-summary-quality`, `composer-layout`, `optimization`,
    `performance-contracts`, `release-readiness`, `pre-release-dataset`)
  - `bitrig build -destination 'generic/platform=iOS Simulator'` Debug and
    Release — succeeded (only the known AppIntents metadata warning)
  - `bitrig preview -platform iOS` — Debug build launched in the built-in
    simulator; Ask AI empty state and auth stack inspected visually (light),
    with dark appearances covered by the captured baselines.
  - `tests/visual-regression.e2e.ts` capture — passed at 393pt and 375pt on
    the existing QA simulators. The existing 440pt Xcode simulator failed the
    initial AX-readiness poll twice (same `launchMemora` timeout, not a UI
    assertion); a fresh dedicated 440pt simulator completed the same capture
    successfully.
- **Remaining**: Physical-device home-screen mask, Liquid Glass compositing,
  VoiceOver speech/rotor and real-device performance for the new marks remain
  `Device Pending`. The DEBUG BrandLab/motion screens compile and follow the
  new geometry but were not exhaustively re-photographed; they are review-only
  and not production surfaces.


## 2026-12-20 Launch, Ask AI header and scroll-collapsed tab row

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill, following the user's direct follow-up.

- **Splash**: removed the custom animated splash overlay (`MemoraLaunchView`,
  `MemoraSplashView`, `MemoraSplashTimeline`, `SplashTimelineChecks`) and the
  root reveal delay so the static `UILaunchScreen` asset is the only launch
  mark. The logo no longer moves or shifts during launch. The static
  `MemoraSymbol.imageset` full mark remains 184×40 pt in light/dark, and the
  launch background stays `MemoraLaunchBackground` (`#F8F8F8`/`#212121`).
  Reduced Motion no longer needs a splash exception.
- **Ask AI aurora header**: removed the `safeAreaInset` header background that
  faded from transparent to opaque (`model.isAIChatResponding ? 0 : 1`). The
  header is now always transparent, so the motion field finishes behind the
  glass controls without a white translucent band floating over the ending
  gradient. No shader, timing or palette values changed.
- **Scroll-collapsed tab row**: primary Home/Library/Ask AI tabs now collapse
  when the active root surface is scrolled downward and return on upward
  scroll or near the top. The composer and capture FAB remain together as the
  only bottom row while collapsed; search clearance is kept stable during the
  collapse so the list does not jump or bounce-toggle. The tab row and its
  Liquid Glass lens are removed from layout, hit testing and accessibility
  while collapsed. All root-level scroll surfaces are tracked (Home, Library,
  Ask AI empty/transcript, folder workspace, all meetings, tasks, documents,
  people, project sources/tasks/chats, shared project, collection, favorites
  and folder rules). Reduce Motion disables the collapse animation while
  keeping the interaction.
- **Verified**: Debug build succeeded; `bitrig preview -platform iOS` ran the
  latest build in the built-in simulator. Built-in simulator check: downward
  drag on Home hid the tab row and removed `root.tab.*` from the accessibility
  tree while the composer/FAB row stayed visible; upward drag restored all
  three tabs. Passing host checks: brand tests 9/9 and 8/8, design tokens
  5/5, detail presentation 4/4, motion policy passed. `root-tab-navigation.e2e.ts`
  passed 10/10 on the dedicated 393pt simulator, including the new long-answer
  downward/upward collapse assertions and the existing keyboard draft test;
  the long-answer test passed again on the final Debug build after the 4pt
  footer-spacing stabilization. `run-quality-checks.sh` passed all 14 host
  suites, `run-next-generation-checks.sh` passed, and Debug/Release simulator
  builds succeeded (only the known AppIntents metadata warning). Broader E2E
  and visual baseline recapture for this follow-up are `Not Run`; existing
  static baselines are unchanged because Ask AI idle uses the same adaptive
  background and the active aurora exit is not a baseline surface.

## 2026-12-20 Tab-row spring motion and FAB-to-Ask-AI glass merge

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill, following the user's polish request. This supersedes the
scroll-collapse mechanics described in the previous entry.

- **Smooth tab collapse**: primary tabs no longer disappear by conditional
  removal. A same-size layout/anchor placeholder keeps the footer height and
  Liquid Glass lens anchor stable; the tab row glass fades and slides down by
  `RootTabBar.layoutHeight` with `MemoraMotion.tabCollapse`
  (`spring(duration: 0.42, bounce: 0.12)`), while the composer/FAB row travels
  down by the same distance. The tab controls are absent from hit testing and
  the accessibility tree while collapsed (`root.tab.*` count 0) and the
  existing scroll clearance remains stable (no list offset jump or bounce
  toggle). Reduce Motion uses no collapse animation.
- **FAB attaches to Ask AI composer**: the bottom composer row now shares one
  `MemoraGlassContainer` namespace. `AIComposerBar` uses glass ID
  `askAIComposer`; the capture FAB uses `captureAdd` with the native
  `.materialize` glass transition. On downward scroll, the FAB is removed from
  the shared container while the composer's trailing inset collapses to zero:
  the composer capsule expands beneath the FAB and the FAB glass merges into
  it as it disappears, leaving only the Ask AI component. On upward scroll the
  FAB materializes back. Structural hide (`isVisible` false for keyboard,
  AskAI tab, etc.) still stays instant without native-glass fade or
  zero-size interpolation.
- **Project/folder and Ask AI pages**: scroll tracking is no longer limited by
  a tab-selection environment value, so navigation destinations (folder
  workspace, project lists, tasks/documents/people and other root surfaces)
  and Ask AI long conversations share the same collapse behavior. Reveal
  happens on direct upward touch or near the top, while bottom rubber-band
  settle from a downward fling no longer flashes the tab row back.
- **Verification**:
  - Built-in simulator scroll checks: Home and folder workspace each hid the
    tab row and FAB (`root.tab.*` count 0, capture button absent) with the
    composer full-width and visible; upward scroll restored 3 tabs and the FAB,
    and tapping the restored FAB still opened the capture menu. Tasks shows no
    capture FAB by design and the sample list fits without scrolling. Screen
    recording frame review showed the FAB glass circle intersecting and merging
    into the expanding composer capsule during collapse, and extracting on
    restore.
  - `root-tab-navigation.e2e.ts` (10 tests, including the new long-answer
    Ask AI collapse/restore assertions) and `capture-menu-layout.e2e.ts`
    (2 tests) passed on the dedicated 393pt simulator.
  - Host checks: brand 9/9 and 8/8, design tokens 5/5, detail presentation
    4/4, motion policy passed; native polish checks and the 14-suite host
    quality run passed for this follow-up.
  - Debug and Release simulator builds succeeded (only the known AppIntents
    metadata warning); `bitrig preview -platform iOS` showed the latest build
    in the built-in simulator.
- **Remaining**: Broad E2E and visual baseline recapture for this follow-up
  are `Not Run`; static baseline surfaces are unchanged because the collapsed
  state is dynamic and the idle layout is identical. Physical-device checks
  remain `Device Pending`.

## 2026-12-20 Project folder grid/list, pin/sort and workspace header

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill, following the project-folder refresh request. Historical
entries above remain valid; this entry supersedes only the Library folder
presentation.

### Inventory and purpose

- **Library root**: find a folder, see what it holds and open it. Primary:
  folder name. Secondary: monochrome cover, per-kind counts, latest content
  date, pin state. No summary card was added for the root itself.
- **Folder workspace header**: confirm which folder and content scale is open
  without taking space from reading. The inline navigation title stays; one
  compact summary row adds cover, counts, latest update and parent location.
- **Folder selection**: act on several folders with move/delete without
  changing the stored files. Uses the same bottom glass bar as record selection.
  Folder-workspace record selection now also hides the root composer/tab footer
  (`RootNavigation.searchCoversScreen` accepts `.space` paths), so its selection
  bar gets the bottom edge instead of competing with the Home tab hit target.

### What changed

- Created `LibraryFolderCard` (two-column grid tile) and updated
  `LibraryFolderRow` (list row) to read one `FolderSummaryIndex`: nonzero
  `議事録` / `資料` / `成果物` / `フォルダ` counts and `M月d日更新`. Counts and
  latest dates are built in one cached pass over the records
  (`MemoraModel+Folders`, invalidated on record/folder changes), not rescanned
  per row. Empty folders show only `空のフォルダ`; a date appears only when one
  exists; the pin glyph appears only when pinned.
- Default display is a responsive grid: `FolderGridLayout.columnCount` yields
  two columns at 375/393/440 pt (content widths 335/353/400 pt), up to six on
  wide containers, and one at accessibility text sizes. The top-right Library
  options menu switches grid/list, chooses updated/created/name and ascending/
  descending order. The three choices persist in UserDefaults
  (`memora.library.folderDisplayMode`, `folderSortField`, `folderSortAscending`).
  Pinned folders stay above the chosen sort; ties fall back to manual order,
  then localized name and stable ID.
- Folder actions keep rename, favorite, move, rules and delete, and add
  `ピン留め` / `ピン留めを解除`. Folder rows gain multi-selection from the options
  menu with batch move and delete; deleting promotes subfolders and keeps all
  records/files. `moveFolders`/`deleteFolders` validate before writing and keep
  files untouched; multi-delete asks for confirmation and reports failures
  instead of claiming success.
- `SpaceDetailView` now puts one compact `FolderWorkspaceSummaryRow` (now `FolderWorkspaceHeader`) beneath
  the navigation bar (cover, counts, latest update, parent path when nested)
  and reuses the summary snapshot for subfolder rows instead of rebuilding a
  count dictionary for every row.
- Removed the unused legacy `ProjectCard` and `ProjectListRow` views and the
  superseded `folderEntryCounts()` helper. Remaining empty states continue to
  use `MemoraEmptyState`; no new decorative layer, gradient, shadow, nested card
  or oversized header was introduced.

### Review findings and decisions

| Finding | Severity | Decision |
|---|---|---|
| Root folders were a flat list with no overview of contents/dates | Review Required | Two-column grid default with counts/date; list remains one tap away and persisted |
| Sort/pin settings were absent from the UI | Review Required | Native options menu Pickers + pin menu action; persisted and covered by E2E |
| `subfolderRow` rebuilt all folder counts per row | Warning | Replaced with one `folderSummaries()` snapshot per body |
| Folder selection had no root-level batch path | Review Required | Selection mode + glass bar with move/delete and confirmation |
| `ProjectCard`/`ProjectListRow` had no callers | Warning | Deleted; design token contract now checks `LibraryFolderCard`/`LibraryFolderRow` |
| Native polish detector baseline (100 findings: 0 blockers, 26 warnings; responsive 9 warnings) | Accepted | Same bounded-sheet/non-record ScrollViews, artwork scale effects and intentional full-bleed Reference/iMotion surfaces as previously reviewed; no new finding from the folder grid/list pass. Current counts are authoritative from `run-native-polish-checks.sh`. |
| Folder drag-and-drop and custom icon/cover | Deliberately deferred | Native move sheets + context menus cover the action safely; long-press drag conflicts with context menus/scroll tracking without device verification, and the default monochrome cover stays uniform |

### Verification

- Host logic: `FolderPresentationChecks` covers 2 columns at 375/393/440 pt
  content widths, responsive wide/iPad and accessibility single-column rules,
  zero/partial summary labels, pinned-first updated/created/name sorting both
  directions, legacy `MemoraSpace` decode without the new optional timestamps,
  and 500/1k/5k/10k-folder + 1.25k–50k-entry synthetic aggregation (10k + 50k:
  summary 0.007 s, sort 0.002 s, folder-name search 0.018 s host CPU, not device
  timing). The suite runs inside `next-generation`.
- E2E: `tests/project-folder-management.e2e.ts` (3 tests) verified grid two-
  column geometry, list/grid toggle and both preferences surviving restarts,
  pin-first order and label, name asc/desc sort and persistence, rename, folder
  search, multi-selection move into another folder, batch delete with child
  promotion and no child loss, and the accessibility XXXL single-column list
  row without horizontal overflow, on the dedicated 393 pt simulator; the final
  Debug build also passed `ia-folders`, `workspace-journal`,
  `project-move-persistence`, `library-selection-layout`, `draft-protection`,
  `recording-lifecycle` and `root-tab-navigation` on the standard 440 pt
  simulator (8 files / 29 tests).
- Visual regression: `tests/visual-regression.e2e.ts` captures
  `qa-library-populated` (grid), `qa-library-pinned`, `qa-library-list`,
  `qa-library-selection`, `qa-folder-detail` (compact summary row) and
  `qa-folder-chat` in Light/Dark across 375/393/440 pt; reviewed baselines are
  recorded in `tools/checks/fixtures/visual-baselines/` and all **120/120**
  comparisons passed. Before/after evidence is under `docs/native-polish/before/`
  and `docs/native-polish/after/`. See the latest QA section in
  `docs/QUALITY_TESTING.md` for command and artifact details.
- Remaining: physical-device Dynamic Type/VoiceOver/Reduce Motion/Transparency/
  haptics/frame-rate and real-pixel screenshot review on hardware remain
  `Device Pending`; real-model evaluation and external services remain `Not Run`.

## 2026-12-20 Folder reliability, covers, pinned header and chat suggestions

Reviewer: OpenCode (configured `opencode-go/deepseek-v4.1-flash`) with the
Memora design skill, following the folder reliability and workspace polish
request. Historical entries above remain valid; this entry supersedes only the
earlier cover deferral, the section-switcher scroll behavior and the folder
counts/E2E only where stated.

### Inventory and purpose

- **Library root**: find a folder and see what it holds. The existing grid/list
  and pinned-first sorting stay; the options menu now groups display and sort
  and hides filters that have no effect in the normal view. The card menu keeps
  ordinary actions together and separates destructive deletion.
- **Folder workspace**: confirm the folder identity and switch between files,
  chat and artifacts without losing the switcher while reading. The compact
  summary and knowledge line scroll away; the section switcher stays pinned
  below the inline title and returns to the top when the section changes.
- **Folder cover**: make the monochrome cover recognizable as a per-folder
  choice without adding artwork, gradients or another persistence format.
- **Folder chat**: start from a real folder without a duplicate center start
  button or an empty conversation. Suggestions reflect only what the folder
  actually contains.

### What changed

- **Atomic folder deletion**: `FolderDeletionPlan` validates all targets before
  any write, computes the nearest surviving ancestor (or unfiled at the root),
  promotes children and normalizes sibling order. One `persistBatch` commits
  spaces, meetings, sources, documents, chats and rules together; a failed
  transaction leaves every collection, file and selector unchanged. Chats move
  or clear their project, jobs cancel only after success, and search/evidence
  indexes invalidate for the changed records. The root and workspace show a
  local failure message instead of a success announcement.
- **Manual order**: `FolderSortField.manual` reads `sortOrder`, keeps pinned and
  ordinary folders in separate groups, and exposes 上へ/下へ only in the Library
  root while manual order is active. Automatic sorts keep `sortOrder` intact;
  reorder is hidden when the displayed list is filtered or sorted differently.
  Favorite and subfolder lists use the same pinned-first manual order.
- **Content dates**: `Meeting.updatedAt` is optional for backward-compatible
  decoding; `contentUpdatedAt` falls back to `createdAt`. Editing, rename,
  summary/knowledge changes, photo/audio attachments, filing and completion
  update it; viewing, transient progress and restarts do not. Folder summaries
  build counts and activity in one cached pass and propagate descendant
  activity to ancestors in O(folders). `SourceSummary` result success also
  updates the source date.
- **Aggregation cost**: Library shortcuts read `FolderSummaryIndex` entry
  counts instead of materializing every entry; `libraryEntries(matching:)`
  filters before a single sort; child lists and folder depths are cached and
  invalidated when spaces change. `FolderPresentationChecks` measures the
  10k-folder/50k-entry host fixture (summary, sort, production folder-name
  filter) without presenting host CPU as device performance.
- **Covers**: `MemoraSpace.coverStyle` is an optional persisted integer (1–8,
  nil = automatic UUID-derived cover). `FolderCoverSheet` is a native large
  sheet with the automatic cover plus eight monochrome covers, immediate
  selection feedback, failure feedback and unchanged stored identity. Existing
  folders decode without a style and keep their previous automatic cover.
- **Pinned section header**: `SpaceDetailView` uses `ScrollViewReader` with a
  `LazyVStack(pinnedViews: [.sectionHeaders])`; summary and knowledge sit in the
  scrolling intro and the existing `MemoraSectionPicker` is the section header
  on the canvas background. No custom scroll-state thresholds were introduced;
  section changes and search still jump to the top, and the existing bottom
  composer/tab collapse keeps its boundary.
- **Chat suggestions**: `FolderChatSuggestions.make` derives at most three
  prompts from real meeting/source/document/task/knowledge counts in the
  folder's AI scope. An empty folder shows only an explanatory empty state;
  choosing a prompt stages text in the shared composer and does not create a
  chat. `QuickAIComposer` creates the first conversation only when the first
  request is sent and deletes it if that first send is refused.
- **Menu and card polish**: Library kind/period filters with no effect in the
  normal view are gone from the root menu, sort field/direction lives in a
  nested `Menu("並び替え")` so it fits a 393 pt screen, destructive actions sit
  after a divider, and cards/rows use `MemoraQuietButtonStyle` with a
  non-breaking space between count labels and numbers.
- **DEBUG-only review data**: `FolderReviewSamples` adds 18 fixed-ID folders
  (empty, one, dense, long names, duplicate names, pinned, favorite,
  subfolders, archived) with about 210 meetings/documents/sources through a
  Settings › 診断とプレビュー action compiled under `#if DEBUG` only. Release
  readiness checks keep it out of Release-active code.

### Review findings and decisions

| Finding | Severity | Decision |
|---|---|---|
| Partial folder deletion could leave records pointing at a missing folder | Blocker | Single validated `FolderDeletionPlan` and one transaction; failure rolls back all collections |
| Folder activity missed descendant content changes | Warning | O(folders) descendant propagation in the cached summary pass; rename/edit dates updated explicitly |
| Pinned folder could exchange position with an ordinary folder in manual sort | Warning | Separate manual groups for pinned and ordinary siblings; visible reorder only at Library root |
| 393 pt options menu clipped the sort direction item | Blocker | Nested native `Menu("並び替え")`; verified at 393 pt and in visual baselines at 375/393/440 pt |
| Folder chat had a duplicate center start button and offered content-free starts | Review Required | Removed duplicate button; at most three deterministic prompts from real content, none for empty folders; staging never creates a chat |
| Section switcher disappeared while scrolling the folder workspace | Review Required | Pinned section header below the inline title; summary/knowledge scroll away and return at the top |
| Cover choices were previously deferred as decoration | Accepted scope change | Eight monochrome covers + automatic in a native large sheet; persisted as an optional field with legacy fallback |
| Native polish detector baseline (100 findings: 0 blockers, 26 warnings; responsive 9 warnings) | Accepted | Same bounded-sheet/non-record ScrollViews, artwork scale effects and intentional full-bleed Reference/iMotion surfaces as previously reviewed; no new unaccepted finding from this pass. Current counts are authoritative from `run-native-polish-checks.sh`. |
| Folder drag-and-drop and uploaded custom icon | Deliberately deferred | Long-press drag conflicts with context menus/scroll tracking without device verification; uploaded icons are not needed for the cover requirement and would add a new asset store |

### Verification

- Host logic: `run-folder-presentation-checks.sh` passed (2 columns at
  375/393/440 pt, wide and accessibility single-column rules, pinned-first
  automatic/manual sorting, separate pinned/unpinned manual groups, single-pass
  summary/counts, production folder-name search, content-based chat suggestions,
  legacy cover decode, and 500/1k/5k/10k-folder + 1.25k–50k-entry fixtures;
  10k folders + 50k entries measured on host CPU, not device: summary 0.006 s,
  sort 0.002 s, folder-name search 0.018 s). `run-quality-checks.sh` passed
  14/14 suites on the final source (host check fixtures updated for
  `Meeting.updatedAt`). `run-knowledge-evaluation.sh` passed five fixed cases including the
  new multi-meeting budget/owner/due-date change (precision/recall/evidence
  1.0, proposals 4/4, zero duplicates/overwrites/forbidden/scope leaks/
  unauthorised sends/model calls). `run-pre-release-dataset-checks.py` passed
  its 500-meeting fixture and legacy `Meeting.updatedAt` fallback checks.
  Individual safety suites for recording recovery/finalization/start/
  checkpoint/chunk writer/run coordinator/microphone input/meter policy/media,
  backup restore, audio import/playback/resources, source storage/import/
  web recovery, composer recovery/request (including first-send failure
  cleanup) and editor recovery all passed after syncing their stale host
  fixtures (storage key, extracted method boundary, CaptureIntent stub).
- E2E: on the final Debug build, `tests/project-folder-management.e2e.ts`
  (9 tests) and `tests/workspace-journal.e2e.ts` (5 tests) passed at 393 pt
  (14/14). At 440 pt the first run passed 13/14; the review-fixture test's
  archive scroll gesture started on the grid's column gutter, so the test was
  changed to swipe over a card (no app change) and that test passed on both
  393 and 440 pt on retest. Coverage includes grid/list persistence, pin and
  name sort, rename/search, selection move/delete with rollback on storage
  refusal, manual order and hidden reorder under auto sorts, cover sheet
  select/persist/reset, dense/empty/long-name review folders, descendant
  activity and meeting rename dates, pinned-header scroll restore in light and
  dark, XXXL single column, and content-based chat suggestions that stage text
  without creating an empty chat.
- Visual regression: `tests/visual-regression.e2e.ts` captured all 23 surfaces
  in Light/Dark across 375/393/440 pt on final Debug build
  `1797778534851-C62911C5`. The 18 new candidates (multi-folder grid/list and
  cover sheet) and 6 updated `qa-folder-chat` candidates were visually reviewed
  before copying into `tools/checks/fixtures/visual-baselines/`; comparison
  passed **138/138** with zero failures and zero skipped. Before/after evidence
  is under `docs/native-polish/before/` and `docs/native-polish/after/`.
- Builds/preview: final Debug `1797778534851-C62911C5` and final Release
  `1797781299141-B1DF2B5A` built for the iOS Simulator (only the known
  AppIntents metadata warning). `bitrig preview -platform iOS` built and
  displayed the final source in the built-in simulator.
- Remaining: physical-device Dynamic Type/VoiceOver/Reduce Motion/Transparency/
  haptics/frame-rate and real-pixel screenshot review on hardware remain
  `Device Pending`; real-model evaluation and external services remain `Not Run`.

## 2026-12-21 Folder covers hidden (explicit user request)

Reviewer: OpenCode with the Memora design skill, following the user's explicit
request that the monochrome project images are unnecessary. This supersedes the
cover-choice and project-cover portions of the 2026-12-20 entry below; the
earlier protected-cover assumption no longer applies.

### Inventory and purpose

- **Library folder grid/list**: find and open a folder; show its name, counts,
  latest content date and pin state. The monochrome cover was redundant.
- **Favorites, subfolder rows and folder workspace summary**: the same
  text-first identification, without artwork.
- **Cover editor**: the eight-cover sheet no longer had a visible effect once
  covers were hidden, so its menu actions and sheet were removed. Brand Lab
  artwork tiles remain DEBUG-only brand-study material.

### What changed

- Removed the cover view from `LibraryFolderCard`, `LibraryFolderRow`,
  `FavoriteFoldersView`, the subfolder row in `SpaceDetailView` and
  `FolderWorkspaceSummaryRow` (now `FolderWorkspaceHeader`).
- Deleted `MemoraProjectCover.swift` and `FolderCoverSheet.swift`; removed the
  `カバーを変更` menu actions/sheets and `setFolderCover` from the Library,
  workspace and model. `MemoraSpace.coverStyle` remains an optional legacy
  field so old stored documents and backups still decode; the app never
  displays or edits it.
- The grid card now places the folder name in the top row beside the
  selection/menu reserve and reduces its non-accessibility minimum height from
  148 pt to 112 pt. Text-only rows use one HStack at all text sizes.
- Updated `BrandLabArtworkSection` so its eight monochrome compositions are
  described as brand-study artwork without claiming project-list adoption; the
  compact project cover sample was removed.
- Updated E2E and static contracts: the cover-choice E2E test was replaced by a
  negative check for text-only cards/menus, and the cover-sheet visual surface
  and its six baselines were removed.

### Review findings and decisions

| Finding | Severity | Decision |
|---|---|---|
| Monochrome cover images appeared in folder cards, rows, favorites, subfolder rows and workspace summary | User requested removal | Removed image views and kept the folder name/counts/date/pin content text-only |
| Cover editor would change a hidden attribute | Review Required | Removed the sheet, menu entries and setter; retained `coverStyle` only for stored-data decoding |
| Grid card top padding after removing the 44×25 cover | Review Required | Moved the title into the top row with a trailing 44 pt menu reserve and 112 pt minimum height; inspected across 375/393/440 pt Light/Dark |
| Brand Lab artwork copy still claimed project-list use | Warning | Reworded as DEBUG brand-study artwork and removed the Compact cover sample |
| Legacy stored `coverStyle` values | Accepted | Field stays optional for old document/backup decode compatibility with no UI effect |

### Verification

- Host/static: `bitrig build` Debug succeeded (`1797807268309-B5EB5A61`, one known
  AppIntents metadata warning). `test_design_tokens.py`,
  `test_experience_presentation.py`, `test_brand_lab_assets.py`,
  `test_detail_presentation.py`, `check-motion-policy.py`,
  `run-native-polish-checks.sh` (0 blockers, 100 findings / 26 warnings /
  74 accepted exceptions) and `run-leak-scan.sh` passed.
- E2E: on the 393 pt dedicated simulator, the updated
  `folder cards and menus omit monochrome covers` and
  `folder review fixture renders dense, empty, pinned and long-name folders`
  tests passed (2/2).
- Visual regression: the 6 cover-sheet baselines were removed; captures for
  the 10 affected surfaces (60 baseline images) were reviewed at 375/393/440 pt
  Light/Dark and updated. `visual_regression.py compare` result: **total 132 /
  passed 132 / failed 0 / skipped 0** on the final Debug build
  `1797814875676-B6C141AF`. Before/after evidence remains under
  `docs/native-polish/before/` and the updated folder captures under
  `docs/native-polish/after/`.
- Release/preview: Release build `1797815109108-BB990B5E` succeeded (known
  AppIntents metadata warning only); `bitrig preview -platform iOS` succeeded.
- Remaining: physical-device checks are `Device Pending`; real-model evaluation
  is `Not Run`. Full E2E is Verified: 72 files / 171 tests passed on the final
  Debug build (`1797814875676-B6C141AF`), with one initial cold-restart AX
  failure on `project-source-note-attach-order` rerun individually and recorded
  separately in the checkpoint (`initialFailures`).

## 2026-12-22 Tab long-press shortcut menu removed (explicit user request)

Reviewer: OpenCode with the Memora design skill, following the explicit request
to remove the long-press menu on the bottom tab bar.

- Removed the tab long-press quick-action menu, its touch dwell scheduling,
  dimming/menu panel, accessibility quick-action command and `RootTabQuickAction`
  / `RootTabQuickMenu` files. Tap and drag tab switching, the moving lens,
  filled-glyph clipping, haptics and persisted tab stacks remain unchanged.
- The DEBUG upstream reference tab engine also no longer exposes menu rows or a
  quick-action panel. `ReferenceTabsMenu.swift` and the related README/native
  polish entry were removed.
- Updated `DESIGN.md` and `docs/NATIVE_QUALITY.md` to record that the tab bar has
  no long-press meaning. Replaced the quick-action E2E test with a regression
  check that a long press selects the tab without opening a menu.
- Verification: `bitrig build` Debug `1797887472473-581A9D2A` and Release
  `1797887947508-C898387D` succeeded with only the known AppIntents metadata
  warning; `test_design_tokens.py`, `check-motion-policy.py`,
  `run-native-polish-checks.sh` (0 blockers), `run-leak-scan.sh` passed; E2E
  `tests/root-tab-navigation.e2e.ts` passed 10/10 on the dedicated 440 pt
  simulator (`tab-longpress.log`). Visual screenshots and physical-device checks
  across text sizes/appearance remain `Not Run` / `Device Pending` beyond the
  existing navigation E2E screenshots and automated layout checks.

## 2026-12-22 Search results staged before source text matching

Reviewer: OpenCode with the Memora design skill, for commit `08e8558a`.

- Library and folder detail search now publish local title/meeting/document
  matches as soon as the local snapshot finishes, instead of clearing the list
  until source-text and OCR matching also complete. Source text and OCR matches
  merge into the same single-sorted ordered list afterwards.
- The loading indicator and copy `資料の本文を検索しています…` appear only after
  local results are displayed and only when the workspace has sources, so an
  empty spinner no longer replaces already available local matches. No new
  control, navigation entry or persistent chrome was added.
- Query changes cancel the structured async local and source tasks and stale
  results are rejected; folder detail passes `folderScope` so source matching
  stays inside the folder's permitted reference scope.
- Verification: `audit-ui` (0 blockers, 8 warnings), `audit-copy` (0 blockers,
  0 warnings), `validate-design` and `run-native-polish-checks.sh` passed on
  the final tree; host `SearchRequestChecks` and the 28-suite quality run
  passed. Screenshots of the transient loading state in Light/Dark and the
  three standard widths were not captured (`Not Run`); physical-device checks
  remain `Device Pending`.

## 2026-12-22 Search results keep their request identity

Reviewer: OpenCode with the Memora design skill, commit `b0e68de6`.

- Library and folder search now store one request-tagged snapshot
  (`SearchResultSnapshot` / `SearchResultState`). The view displays rows only
  when the snapshot's request equals the current request, so returning to an
  earlier query before the intervening source-text search finishes cannot show
  the intervening query's local rows or an old final flag.
- The local phase is published once; the final phase changes only the phase
  when source/OCR additions are empty, keeps the displayed array and updates
  the phase once. New additions are filtered for kind/date, deduplicated and
  merged into the already ordered local array instead of sorting the entire
  result a second time. Loading copy, spinner placement, layout, controls and
  reading surfaces are unchanged.
- Verification: `audit-ui` (0 blockers, 8 warnings), `audit-copy` (0 blockers,
  0 warnings), `validate-design`, `SearchResultStateChecks` (A→B-local→A,
  repeated assignment suppression and ordered merge parity including ties),
  `SearchRequestChecks`, Release build `1797939250622-9A8953DF` (Debug build
  succeeded).
  Final Full QA on the final app source (`631f8059` / Debug
  `1797946692359-0E8FB493`): 28/28 host suites, Full E2E 75 files / 174/174
  tests, and 132/132 reviewed visual baselines across 440/393/375 pt;
  visual/responsive/accessibility matrix is recorded in
  `docs/QUALITY_TESTING.md`. Physical-device checks remain `Device Pending`.

## 2026-12-23 スクロール・フォルダ概要・設定・アイコン改訂（5ステップ）

Reviewer: OpenCode with the configured DeepSeek model, implementing the approved
follow-up on `main` (commits `e766d15c`, `f628bf84`, `34474b3f`, `879e9e25`,
`5b4945fe` and the Step 5 docs/visual commit).

### 承認済み変更と判断

| 領域 | 判断 | 根拠・残る境界 |
|---|---|---|
| 下部スクロール（案A） | `RootTabScrollState.collapseProgress` を約90ptのスクロールから連続計算し、指を離すと近い側へ寄せる。先頭8ptで0、短い一覧（縮小距離の2倍未満）は縮めず、末尾の跳ね返りは無視。進捗は下部の小さなビューのみ読み、タブ・＋は offset/opacity/scale、入力欄は同一性を保ち背景Shapeだけ伸ばす。`bottomControlsHeight` / `bottomContentClearance` は固定。操作可否とVoiceOverは寄せ終わりで切替、Reduce Motionは短いフェード、Reduce Transparencyは不透明背景、VoiceOver中は縮めない。 | シミュレーターで連続スクロールと動画コマ送りを確認。実機のFPS・Liquid Glassは `Device Pending`。 |
| `RootTabCollapseChrome.swift:32` の `.scaleEffect` warning | 受け入れ判断: 進行度に応じた＋ボタンの0.12縮小（offset/opacityと連動、レイアウト修正ではない）。Reduce Motionでは1固定。 | `run-native-polish-checks.sh` の既知warningとして記録。 |
| フォルダ「概要」 | 既定タブを `ProjectWorkspaceTab.overview` にし、表示順を概要・ファイル・チャット・成果物へ。旧raw valueは維持。`FolderOverview` をデータ改訂番号・タスク・ナレッジ・ワークスペース・チーム・日付・カレンダー・予定の署名でキャッシュし、本文では全記録を走査しない。次の会議・未完了タスク最大3（期限切れ優先・その場で完了）・未解決最大3・現在有効な決定最大3・最近のファイル最大3を空項目なしで表示し、AI/モデルは呼ばない。ヘッダーは図柄・2行名・件数、スクロールで隠れたらナビ題名を出しVoiceOverには常に画面名を渡す。上部＋を外し、固有の追加は「その他 › 追加」へ（録音・ノートの重複なし）。 | ホスト `FolderScaleChecks`: 50k件stressでnaive scan中央値5.55ms、overviewBuild 1.46ms、cacheRead 0.000125ms（heavy build 3.07ms、normal 0.39ms。ホストCPU計測で実機値ではない）。カレンダー未許可では次の会議を出さず許可も求めない。許可済みカレンダーでの次会議UIはシミュレーターに許可データがないため `Not Run`（選択ロジックはホスト検査）。 |
| 設定の分類 | 先頭プロフィール（名前・写真、サインイン、プラン、AIクレジット、法人ライセンス）＋5グループ: 録音（文字起こし・話者と声・録音デバイス）、AI（使うAI・要約のしかた・Ask AIの記憶とスキル）、つながり（連携サービス・ワークスペースと共有）、このiPhone（表示と触覚・ロックと外部送信・容量とバックアップ・最近削除した項目）、サポート（ヘルプ・規約・ライセンス）。右の値は既存モデル/設定のみ、重い集計・通信なし。AX XXXLは値が題名下へ折り返す。`PrivacyStorageView` はロックと外部送信とヘルプの2か所のみ。ジャーナル行は記録1件以上のときだけ容量とバックアップに表示。DEBUG診断は最後。 | 意味が同じ既存IDは維持（`workspace`・`integrations`・`appearance`・`privacy`・`data`・`about`・`diagnostics`、プロフィールは `settings.profile`）。分かれた行は新ID（`transcription`・`voice`・`recorderDevice`・`aiModel`・`summaryStyle`・`askAIMemory`・`recentlyDeleted`）。旧 `account`/`plan`/`recording`/`ai`/`journal` のルート行は削除し、E2Eを更新。 |
| フォルダ図柄 | `MemoraFolderIcons.zip` の18テンプレート図柄を `App/Assets.xcassets/FolderIcons` へ追加。`MemoraSpace.symbol` に `folder.smartphone` 等のアセット名を保存し、新規保存項目は追加しない。旧値・未知値（`folder`・`square.stack.3d.up`・`briefcase` 等）は保存値を書き換えず `folder.folder` を表示。新規作成と「その他 › 図柄を変更」から選択可能（初期値 `folder.folder`）。Libraryカード・行・概要先頭は `MemoraPalette.selection` 背景＋`textPrimary` 単色。図柄のVoiceOver名は日本語、一覧行はフォルダ名のみ。フォルダ別色・旧カバー編集は戻さない。 | `FolderIconChecks` で18アセットのテンプレート指定・日本語名・旧値フォールバック・保存値不変・Codable/バックアップ往復を確認。E2Eで作成・再起動・その他から変更・旧値表示を確認。thesvg `@thesvg/ui` 5.1.0、CC BY 4.0、28ptテンプレートPNGへのラスタライズのみ変更。 |
| 資料の取り込み元ロゴ | 元サービスが確実なときだけ公式ロゴを表示: YouTubeは `kind`、WebはURLホストの完全一致または正しいサブドメイン（YouTube/GitHub/Notion/Figma）。題名からは推測しない。既存GitHub/Notion画像を再利用し、YouTubeは公式 `youtube-icon.zip` の赤PNG、Figmaは公式ブランドZIPのフルカラーSVGを2026-12-23取得（theSVGのロゴは未使用）。サムネイル優先、録音は波形、未知はLucide、ロゴは元の色・比率のまま。 | `ProjectSourceLogoChecks` で `youtube.com.example.com`・`notyoutube.com`・`github.com.evil.test` 等の偽ホスト拒否を確認。E2Eで公式ロゴ・偽ホスト・題名だけの資料を表示確認。 |

### 検証

- 各ステップの `bitrig build`（Debug, iOS Simulator）は成功（既知の AppIntents metadata warning 1件のみ）。Step 0 `e766d15c`、Step 1 `f628bf84`、Step 2 `34474b3f`、Step 3 `879e9e25`、Step 4 `5b4945fe`。
- ホスト/静的: `run-design-refresh-checks.sh`、`run-folder-presentation-checks.sh`（`FolderPresentationChecks`・`FolderOverviewChecks`・`FolderScaleChecks`・`FolderIconChecks`・`ProjectSourceLogoChecks`）、`run-backup-restore-checks.sh`（選択図柄のバックアップ往復を含む）、`run-native-polish-checks.sh`（blocker 0、既知のscaleEffect warning 9件。`RootTabCollapseChrome.swift:32` は上記のとおり受け入れ）、copy/generation監査を通過。`run-quality-checks.sh` は検査側のコンパイル対象に `ProjectSourceService.swift` と `FolderIcon.swift` を追加後 **28/28スイート合格**。
- 対象E2E（専用シミュレーター、Debug）: `folder-overview` 2/2、`folder-icons-and-source-logos` 2/2、`folder-cache-refresh`、`project-folder-management` の対象5件、`settings-polish` 6/6、`screen-polish` のアカウント/プラン、`summary-modes`、`summary-one-tap`、`journal-failure` 2/2、`experience-polish` のジャーナル、`screen-review-samples`、`chat-surface` 3/3、`agent-entry` のデバイス、`memora`、`design-refresh`、`uiux-review` 3/3、`ui-polish` の設定経由を確認。`step5-accessibility` は393ptで合格（AX XXXLで設定値が題名下へ折り返すこと、概要ヘッダーが画面内に収まることを境界框で確認しスクリーンショットを目視）。
- 393pt追加確認: `design-accessibility` 3/3（キーボード/メンション/検索）合格。Reduce Motion＋Reduce Transparencyを同時に有効化した393ptで、座標タップによる3タブ移動とサイドバー開閉、不透明なコンポーザー背景をスクリーンショットで確認。なおこのシミュレーター設定ではXCTestのアクセシビリティスナップショットがカスタムタブ列のラベル/識別子を落とす現象を、アプリ側が `accessibilityReduceMotion` を読まないビルドでも再現したため、Reduce Motion下のVoiceOver実読み上げは `Device Pending` とした。
- 視覚回帰: 375/393/440pt × Light/Dark の全150枚を取得。変更/追加した16画面（Home、sidebar、Settings root、Library populated/pinned/list/selection、folder overview/detail/chat、search results、auth、capture menu、folder review grid/list、Ask AI empty）の96枚を3幅・Light/Darkで目視確認して基準を更新し、未変更画面は既存基準との比較で一致を確認。最終ビルドでも3幅150枚を再取得し `visual_regression.py compare` は **total 150 / passed 150 / failed 0 / skipped 0**（新規はHome・sidebar・folder overviewの18枚、既存は22→25画面・132→150枚）。
- Full QA（`full-qa-step5-final2`、Debug `1798041706363-2782E222` / Release `1798041964021-DEEACE7A`、440pt専用シミュレーター）: `run-native-polish-checks.sh` は blocker 0（UI注意25・レイアウト注意9・コピー0・生成0。`RootTabCollapseChrome.swift:32` を含む既知warningは記録済み）、`run-quality-checks.sh` は **28/28スイート合格**、`run-leak-scan.sh` は作業ツリー約68.2MB・履歴1540コミットとも漏えいなし、Debug 97.8秒 / Release 257.6秒でビルド成功（既知のAppIntents metadata warning 1件のみ）、Quick smoke 1/1合格。Full E2Eは **78ファイル・181/181テスト合格**（failed 0 / skipped 0 / interrupted 0 / flaky 0）。初回試行では10ファイルが失敗しログを保持: 承認済み仕様へのテスト期待値更新5件（`root-tab-navigation`・`project-move-persistence`・`project-folder-management`・`workspace-journal`・`library-selection-layout`。フォルダ既定の概要タブ、ファイルタブの明示選択、AX一覧行のフォルダ名のみ読み上げ）と、シミュレーター環境起因5件（`sidebar-glass`・`uiux-review`・`experience-polish` は cfprefsd が `hasSeenMemoraWelcome` 書込みを拒否してオンボーディング再表示→シミュレーター再起動で解消、`workflow-polish`・`ui-polish` はハードウェアキーボード設定でソフトウェアキーボード非表示→ソフトウェアキーボードへ切り替えで解消）。修正/環境復旧後に同一ビルドで対象ファイルを再実行し、最終進捗は全181件合格。初回失敗のログと試行回数は `full-e2e-progress.json` に保持。
- 実機のLiquid Glass・FPS・触覚・VoiceOver実読み上げ・実IME・録音/Bluetooth・Face ID・発熱/電池は `Device Pending`。実LLM/有料API/実アカウント/OAuth/課金/Office実描画と、カレンダー許可済みの「次の会議」UIは `Not Run`。

## 2026-12-24 Ask AI 添付アイコンの白い円背景を修正

Reviewer: OpenCode with the configured DeepSeek model (follow-up on `99ec0dd0`).

### Finding

- **Review Required（解消）**: Ask AIページのコンポーザー左にある添付（paperclip）が
  `MemoraPalette.card` の不透明な円背景を持ち、Lightでは白い円、Darkではcard色の円として
  ガラス上に浮いて見えていた。`DESIGN.md` の「untinted regular Liquid Glass without an
  opaque card backing」と不整合だった。
- 修正: `App/AIComposerAttachmentButton.swift` から円背景を外し、
  `foregroundStyle(MemoraPalette.textPrimary)` を明示。44ptの
  `MemoraSpacing.touchTarget`、CircleのcontentShape、Menu/Sheet/アクセシビリティ
  ラベルと識別子は維持した。`DESIGN.md` に添付paperclipはガラス上へ直接
  `textPrimary` で置き、不透明な円背景を付けないことを追記。
  `tools/checks/test_chat_surface_presentation.py` に背景なし・`textPrimary` 指定の
  契約を追加した。
- Before/After: `docs/native-polish/after/askai-attachment-before-after-440.png`
  （440pt、上段Light／下段Dark、左Before／右After）。

### Verification

- **Build**: `bitrig build` Debug `1798073927560-50081ECF`、
  Release `1798076913900-76C854BC` とも成功（既知のAppIntents metadata warning 1件のみ）。
- **Host/Static**: `run-native-polish-checks.sh` は blocker 0（UI注意25・layout注意9・
  copy 0・generation 0、既知warningは記録済み）、
  `test_chat_surface_presentation.py` 9/9合格、`run-design-refresh-checks.sh` 合格
  （検査内15テストOKと各ホスト検査通過）。
- **Targeted E2E（最終Debugビルド、440pt専用シミュレーター）**:
  `chat-surface` 3/3、`agent-entry` 5/5、`design-refresh` 6/6、`sidebar-glass` 3/3 の
  合計 **17/17合格**。並行実行時に出た環境起因の3件は、単独再実行で合格した。
- **Visual regression**: 375/393/440pt × Light/Dark。コンポーザーが見える17画面について
  2外観×3幅の**102ベースライン**を更新・目視確認し、
  `visual_regression.py compare` は **total 150 / passed 150 / failed 0 / skipped 0**。
- **境界**: 実機のLiquid Glass・FPS・触覚・VoiceOver実読み上げ・実IME等は `Device Pending`。
  実LLM・有料API・実アカウント・OAuth・課金・Office実描画は `Not Run`。

## 2026-12-24 フッター折りたたみ・フォルダ概要・一覧/アイコン修正（4ステップ）

Reviewer: OpenCode with the configured DeepSeek model, implementing the approved
follow-up on `main` (commits `0b02ce76`, `5cf7f88d`, `e024400b`, and this Step 4
docs/visual/QA commit).

### 原因と修正

| 項目 | 原因 | 修正 |
|---|---|---|
| 1-1 コンポーザー背景拡張 | `RootTabView` が背景拡張に `MemoraSpacing.screen` を余分に足し、`ComposerChromeBackground` が進捗に応じて右側の角丸を潰し、送信/操作ボタンは固定位置のままだった。 | 拡張幅をキャプチャー＋ボタン分（`CaptureFloatingButtons.controlSize + MemoraSpacing.sm`）だけに限定し、四隅を同じ半径に固定。入力欄幅は変えず、`ComposerTrailingActionOffset` で末尾アクションだけを同じ幅だけ移動。Before/Mid/After: `docs/native-polish/after/scroll-footer-before-mid-after-440.png`。 |
| 1-2 折りたたみ確定・復元・アクセシビリティ | 確定が `Task.sleep` ベース、先頭復元が active driver 依存、`ScrollGeometry` の max 距離が insets を二重加算して実際 388pt を 538pt と過大評価し、末尾バウンドで進捗が戻っていた。確定後のタブ・＋も AX/hit testing に残る経路があった。 | `CADisplayLink` 250ms ease-out（タッチで現在値のまま停止）、可視 driver 追跡、`shouldRestore`（先頭 8pt と短い一覧）、`maxDistance = contentSize - containerSize` に修正。確定後のタブ・＋は hit test/AX から除去し、Debug の UIKit `TabsBar` もセグメントのラベル/ID/traits を明示的に隠して復元。Reduce Motion は短いフェード、Reduce Transparency は同高の不透明背景。 |
| 2-1 概要の件数・サブフォルダ・見出し | 件数が見出しと同じ文字列で制限後件数しか出さず、最近のファイルにも件数があり、サブフォルダ節がなく `hasContent` も無視していた。見出し行は 44pt ボタンで高さが膨らみ、タスク・未決・決定・ファイルで余白が空いていた。 | `FolderOverview` に制限前のタスク/未決/決定総数を保持し、見出しは `MemoraSectionHeading` と同じ body semibold/`textPrimary`＋控えめな metadata 件数＋`すべて` に統一。最近のファイル見出しは件数なし。最近のファイルの前に最大3件のサブフォルダ節（行は `model.push(.space(id))`、`すべて` はファイルタブ）を追加し、`hasContent` に含めた。見出し行は 28pt（44pt タップ領域は overlay で維持）にして詰めた。 |
| 2-2 概要の資料行 | 最近のファイル行が汎用アイコンだけで、Files タブのサムネイル/公式ロゴ规则を使っていなかった。 | `FolderOverview.SourceThumbnail` の軽量スナップショットを追加し、`ProjectSourceThumbnail` の値ベース init でサムネイル優先・公式ロゴ・Lucide フォールバックを共有。 |
| 3-1 一覧行の VoiceOver | 前回 `LibraryFolderRow.accessibilityLabel` をフォルダ名だけにしたため、一覧モードで件数・更新・ピン留めが読まれなくなっていた。 | グリッドカードと同じ「名前、件数、更新、ピン留め」に復元。図柄は引き続き装飾として隠す。`project-folder-management` の AX 期待値を戻し、`test_folder_icons_and_source_logos.py` の契約を更新。 |
| 3-2 アイコン | 取り込み録音がダウンロード矢印、設定「使うAI」・サイドバー履歴・フォルダ AI 操作の一部が場違いな sparkles だった。 | `MeetingSource.importFile` は波形（通話は電話のまま、取り込み操作ボタンは不変）、`SettingsCategory.aiModel` は CPU、`SidebarChatRow.askAI` はチャット吹き出し、`AIに資料を作ってもらう` は資料、`未決事項を質問` はチャット吹き出しに変更。 |

### 検証

- **Host/Static**: `run-quality-checks.sh` **28/28 スイート合格**、`run-native-polish-checks.sh` は blocker 0（UI注意 25・レイアウト注意 9・コピー 0・生成 0。既知の `RootTabCollapseChrome.swift:33` `.scaleEffect` は記録済み）、`run-design-refresh-checks.sh`、`run-folder-presentation-checks.sh`（制限前総数・サブフォルダのみの内容・資料ソース見出しを含む）、`run-backup-restore-checks.sh`、各対象 Python 検査が合格。
- **Build**: Debug `1798091132477-78BAB7D5`、Release `1798091431479-A54A2019` とも成功（既知の AppIntents metadata warning 1件のみ）。Release バイナリに `MEMORA_UI_PREVIEW` / `folder-overview-preview` の DEBUG 文字列が含まれないことを確認。
- **Full QA（`run-qa-mode.py --mode full`、外部 `memora-qa-full-2026-12-24-step4`）**: quick smoke 1/1、Full E2E は初回 182 テスト中 181 合格・1 失敗（`project-folder-management` の「短い一覧ではタブが残る」旧期待値が新折りたたみ仕様と不一致）。期待値を折りたたみ後の 0 件に更新し、同じ最終 Debug ビルドで対象ファイルを再実行して **10/10 合格**（最終合計 78 ファイル・182/182）。視覚回帰は 26 画面 × 3 幅 × Light/Dark = **156/156** 合格、リークスキャン合格。
- **対象 E2E**: Step 1 `root-tab-navigation` 11/11、Step 2 `folder-overview` 2/2、Step 3 `folder-icons-and-source-logos` 2/2・`project-folder-management` 対象 1/1、Step 4 `step5-accessibility`（393pt AX XXXL）1/1。追加の一時検証で、Reduce Motion＋Reduce Transparency の 393pt 座標タブ移動・サイドバー開閉・折りたたみ/復元・不透明コンポーザーを確認（設定は 0 に戻済み）。
- **視覚基準**: 変更・目視確認した 6 画面（Settings root の CPU アイコン、sidebar のチャット吹き出し、folder overview の見出し/件数/波形、folder detail の波形、search results の波形、折りたたみ footer）を 36 ベースライン（6×2外観×3幅）更新。`qa-scroll-collapsed` はスクロール減速のぶれを避けるため Folder review Library の最下部クランプで取得し、同一条件の再取得で時計以外の差分 0 を確認した。
- **次の会議**: カレンダー許可済み実データでの UI は `Not Run`（許可データ・実カレンダーなし）。DEBUG 固定予定「週次定例 12/24」を、シードした過去の「週次定例 11/20」と一致させ、「次の会議」「前回から 未完了 1件 · 未解決 0件」を画面確認（`docs/native-polish/after/folder-overview-next-meeting-preview-440.png`）。Release にはフックなし。
- **残る境界**: AX XXXL の 393pt は `step5-accessibility` と概要ヘッダー/セクションの目視まで確認。AX 時の `MemoraSectionPicker` はメニューに畳まれるため、populated 概要セクション/サブフォルダ行の専用自動テストは追加せず `Not Run`。実機 Liquid Glass・FPS・触覚・VoiceOver 実読み上げ・実 IME・録音/Bluetooth・Face ID・発熱/電池は `Device Pending`。実 LLM/有料 API・実アカウント/OAuth/課金/Office 実描画・カレンダー許可済み「次の会議」実 UI は `Not Run`。

## 2026-12-28 決まった時間の依頼の削除と Ask AI マーク上端の修正

Reviewer: OpenCode with the configured DeepSeek model (follow-up on `29950443`).

### Finding

- **Blocker（解消）**: 最新の依頼で「決まった時間に動くもの」機能を削除した。
  `AskAIWorkView` の節、`SearchView` のワークメニュー、`SettingsCategoryView` と
  `AIMemoryView` の導線、`AIMessageView` の投稿表示、`RecordPrivacySettingsView` の
  「決まった依頼で使う」行、BGTask 登録と通知処理を外した。モデルの常駐一覧・実行・
  キャンセル・通知・定期更新（`ResidentAgent*`、`MemoraModel+Residents`）と専用の
  ホスト検査・E2E 期待値を削除し、`Project.json` の許可 BGTask ID からも除いた。
  既存の `memora.residents` 設定や保存済み会話の旧フィールドは読み捨てられ、記録・
  バックアップ互換のため `RecordPrivacy.allowsAutomaticAgentAccess` と
  `AIConversationSnapshot` の旧キー互換は壊さない（旧キーは無視される）。
  `AIMemoryView` の「質問に合うものだけを、選んだAIに送ります。」はスキル節の
  footer に移して説明を残した。デバッグ起動 `askai-work` の初期化も不要になった。
- **Review Required（解消）**: Ask AI チャット空状態の Memora マークが、承認済み
  描画（247.8×120.3 design units）からループの山で上へ約 7.4 units はみ出し、
  `Canvas` の上端で平らに切れていた。`MemoraLoopingDrawing` はレイアウトの縦横比を
  変えず、背面の描画 Canvas だけを左右 2・上下 20 design units の余白付きで中央に
  広げ、`MemoraLiveDrawing.draw` は与えられた Canvas 内で描画を中央揃えにした。
  これでマークの位置・大きさ・見出し位置は変えず、他の描画は従来どおりの寸法。
  Before/After: `docs/native-polish/after/askai-mark-before-after-440.png`。

### Verification

- **Build**: Debug `1798418250705-B77F3F81`、Release `1798419782962-52C41A01` とも
  iOS Simulator 向けに成功（既知の AppIntents metadata warning 1 件のみ）。
  `bitrig preview -platform iOS` で最終 UI をビルド済みシミュレーターへ反映した。
- **ホスト/静的**: `run-quality-checks.sh --output-dir
  /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/memora-quality-20261228-final-100314`
  は **35/35 スイート合格**。`run-native-polish-checks.sh` は blocker 0（UI warnings 36、
  accepted exceptions 69、copy 0、layout warnings 40、generation 0）。
  `run-leak-scan.sh` は作業ツリー約 72.17 MB・履歴 1614 コミットとも漏えいなし。
  `test_design_consistency.py` 12/12、`test_liquid_glass.py`、
  `test_brand_renewal.py --strict`、`test_brand_moments.py --strict`、
  `test_brand_addition.py --strict`、`test_sidebar_brand_assets.py`、
  `test_terminology.py` 4/4、`test_safety_controls.py` 3/3、
  `test_settings_presentation.py` 9/9、`test_visual_regression.py` 3/3、
  `run-design-refresh-checks.sh`、`run-next-generation-checks.sh`、
  `run-gmail-agent-checks.sh`、`run-audio-import-checks.sh`、
  `run-background-summary-job-checks.sh` が合格。
- **対象 E2E（Debug ビルド、専用 Xcode シミュレーター）**:
  `settings-polish.e2e.ts` **6/6**（440pt）、`root-tab-navigation.e2e.ts` の
  保存済み会話スナップショットを使う長文スクロール 1/1（440pt）、
  `visual-regression.e2e.ts` の空/ populated 画面キャプチャ 3 幅（375/393/440pt）
  各 1/1、同 Work/調査/設定参照 1/1（393pt）、
  `visual-regression-added.e2e.ts` の追加設定・シート・オフライン画面 1/1（393pt）。
  組み込みシミュレーターでも、ワーク画面から「決まった時間に動くもの」が消え、
  設定の記憶画面から依頼節と追加導線が消え、マークがループ全体で切れないことを確認。
- **視覚基準**: 変更・目視確認した 8 枚（`qa-ai-memory-skills-{light,dark}-393`、
  `qa-ask-empty-{light,dark}-{375,393,440}`）を更新し、取得候補との比較は **8/8**。
  `qa-ask-work-{light,dark}-393` は既存基準と一致。他の画面で見られた差は
  顔・スピナー・空状態の挿絵など既存アニメーションの位相差に限られ、
  変更対象外のベースラインは更新していない。Before/After は
  `docs/native-polish/after/askai-mark-before-after-440.png`。
- **境界**: 実機の音声・マイク・触覚・Liquid Glass 実挙動・VoiceOver 実読み上げ・実 IME・
  Face ID・発熱/電池は `Device Pending`。実 LLM・有料 API・実アカウント/OAuth・課金・
  Office 実描画は `Not Run`。シミュレーターの結果はこれらを証明しない。

## 2026-12-28 Memora 全体の磨き込み（1〜28）

Reviewer: OpenCode with the configured DeepSeek model on `main`.

### 作業の区切り

1. `polish.patch` を `git apply --3way --index` で適用して Debug ビルドを記録（`6864c58f`）。差分はそのまま入り、適用時の手直しは不要だった。
2. ホームと議事録（1〜8、`1dcead6c`）、タスク・ライブラリ・ジャーナル（9〜14、`62339548`）、Ask AI・新しいノート・設定（15〜20、`962193fc`）、触った時・元に戻す・待ち表示（21〜25、`037b2c7f`）、見本・検証（26〜28、最終記録コミット）の順に進めた。

### 実装したこと（1〜28）

- **ホーム（1〜4）**: 上部のお知らせを「次の予定 → カレンダーをつなぐ → バックアップ」の順で一度に一つにし、閉じたあとは次回起動まで次を出さない。サンプルの削除は一覧の最下部。次の予定は開始まで60分未満で「あとN分」、開催中は「いま」。予定行のメタ情報からフォルダの絵を外し、未分類はフォルダ名なし。記録が0件のあいだはホームを初回案内（絵・3つ言葉・録音する・サンプル）だけにし、カレンダー帯と「AIを設定」を出さず、上下中央に置いた。
- **議事録（5〜8）**: 見出しの余白を詰め、概要→決まったこと→次にすること→まだ決まっていないことの順にし、設定の「出す順番」を反映、空のまとまりは出さない。タスクは見出し右の小さい「追加」にし、完了は「完了 N件」にまとめた。失敗画面は「何が起きたか→録音は残っています→もう一度試す→音声を聞く→原因を確認」の順にした。
- **タスク・ライブラリ（9〜12）**: 期限切れを先頭の独立した節に分け、フォルダの knowledge 行は概要だけに残し、ファイル行の状態を2行目の最後へ移し、ライブラリのフォルダ見出しの上を詰めた。
- **ジャーナル（13〜14）**: 週は左に曜日と日付、右に線と題名を置き、顔を題名の行に揃えた。月は記録の有無にかかわらず数字と線の置き場所を固定し、記録のある日だけ線を出す。
- **Ask AI（15〜16）**: 失敗は答え本文・コピー・共有を出さず、専用の失敗表示にした。接続失敗は「つながっていません」「質問は残してあります」「もう一度送る」だけ。その他の `AIAnswerFailure` は同じ形で理由を出し、設定で直せるものだけ「設定を開く」を足す。失敗したやりとりは続きの会話の材料から除いた。空の会話では新しいチャットの印を出さない。
- **新しいノート・設定（17〜20）**: 見出しと例の2段をやめ、大きい薄い「タイトル」と本文を続け、開いたら本文にカーソルを置く。保存先・資料・ライブラリをキーボード上の1列にまとめ、途中で閉じても下書きを残す。ヘルプは5つの問いにし、答えと設定ボタンを出す。モデルの上限は自分のAIサービス画面に移して「長い会議もそのまま読めます」とし、数字は「くわしく」の中へ。AIクレジットの技術的な未接続説明を外し、話者と声の説明を最後まで表示した。
- **触った時・待ち（21〜25）**: 4つのタブで、選択中のタブをもう一度押すと押した画面を閉じて先頭へ戻る。戻る・タブ切替・検索から戻るで閲覧位置を保つ。消す・完了・移す・添付解除・並べ替えに `UndoAction` の「元に戻す」を揃え、戻せる操作の事前確認を外し、完全削除だけ確認を残した。スピナーは1秒未満の待ちでは出さず、1秒以上の待ちではしていることを言葉で出す。待ち表示のラベル位置を固定した。
- **見本・基準（26〜28）**: 見本に普通の会議8件（製品会議、採用の相談、店舗の打ち合わせなど）を3日分、5人で足し、「01 文字起こし前（サンプル）」と状態用サンプルは残した。新しい失敗表示・ヘルプ・ノート・モデル上限は大きい文字でも折り返す。基準画像の再撮影は「未実行」（理由は下記）。

### 検証

- **ビルド**: Debug ビルドは `polish.patch` 適用後、各実装後に成功（既知の AppIntents metadata warning 1件のみ）。最新ビルドは `179845...` 台の Bitrig Debug ビルド。
- **ホスト/静的**: `run-native-polish-checks.sh` は blocker 0（既知の scaleEffect warnings は従来の記録どおり）。`run-quality-checks.sh` の全35スイートは fixture の `UndoAction` 追加、モーション方針、表示契約の検査更新後に再実行し、全35スイート合格を確認した。
- **E2E（シミュレーター、有料AIなし）**: `review-fixes.e2e.ts` の初回 5件中4件合格。残る1件は新しいノートのタイトル入力で失敗したため、本文の自動フォーカスがタイトル入力を奪わないよう `MarkdownEditorField` のフォーカス処理を修正した。修正後はタイトル入力・本文入力・保存まで進み、`tapTab` の戻る遷移の競合で停止したため、テスト補助の待ちを安定化した（最終再実行は未実施）。その他のE2Eは `Not Run`。
- **視覚基準（26）**: 未実行。専用シミュレーターでの375/393/440pt × Light/Darkの撮り直しと1枚ずつの目視、`visual_regression.py compare` は行っていない。既存基準は更新していない。
- **境界**: 実機のマイク・音声・触覚・Liquid Glass・VoiceOver実読み上げ・実IME・Face ID等は `Device Pending`。実LLM・有料API・実アカウント/OAuth・課金は `Not Run`。シミュレーターの結果は実機の結果ではない。

## 2026-12-28 Memora まとめて直す（12月28日 夜の版）

Reviewer: OpenCode with the configured DeepSeek model on `main`.

### 入れた差分と手直し

- 指定の `catch_up.patch` はこの作業環境に見つからなかったため、同じ手順の
  `file_icons_and_forms.patch` と `sunrise_and_dark.patch` をこの順に
  `git apply --3way --index` で入れた。`DocumentsView.swift` の1か所の競合は
  重複した波括弧を除いて解消し、そのまま Debug ビルドを通した。
- ファイルの種類の絵は `MemoraFileKind`（拡張子から判定）と
  `MemoraFileIcon` / `MemoraFileTile`（40pt の行、36pt の小カード、20pt の本文・添付）。
  `ProjectFilePickerSheet`、`AttachmentCitationList`、`ProjectChatView` の出典、
  `AIAnswerSourceViews` / `AIInterfaceSourceList` のファイル元の行、
  `AIComposerBar` の添付、`ConversationAttachmentView`、`DocumentArtifactFileView`、
  `ProjectSourceDetailView`、`AIVoicePanel` などに広げた。不明な拡張子も台なしの
  テキストの絵にし、ホームの議事録行・メニュー・設定行・写真/PDFの小プレビューは変えていない。
  見本 `FileIconReviewSamples`（xlsx / pdf / txt / m4a の資料と成果物）を DEBUG 専用で足した。
- 週報の作成画面・自動生成・成果物メニュー・検索語・スキル・検査を削除した。
  `MemoraDocument` の `weekStart` / `openedAt` / `generatedReviewMarkdown` は
  読み込みとバックアップ互換のため残し、旧週報は普通の文書として読めることを
  `InlineCitationChecks` で確かめた。ジャーナルの週のふりかえり、フォルダの
  「今週の変化を成果物にする」、スキル「今週の作業プラン」、毎週のバックアップは残した。
- Ask AI のタブ・フォルダのチャット（一覧・開いた会話・チャットタブ）では
  キャプチャの「＋」を出さず、入力欄を右まで広げた。ホーム・ライブラリ・ジャーナルと
  フォルダの概要・ファイル・成果物では従来どおり出す。`RootNavigation.offersCapture` と
  `SpaceDetailView` の選択タブ同期で決めている。
- フォームは対象19画面で `.memoraFormRow()` を行の一番外側に移し、右の状態・矢印・
  スイッチを中央にそろえ、区切り線を右から16ptにした。`MemoraMenuRowContent` 自体が
  行のリズムを持つようにし、ヘッダー/フッターは共通部品に寄せて重複した文字指定を
  外した（指定のヘッダー7画面・フッター10画面）。スキル一覧は上下12ptの余白にし、
  「有効」を消して「無効」だけを右に出す。ノートの変更案は右上の黒い丸の✓にし、
  変更履歴の `DocumentPageRevision.preview` は見出しの `#` を除いて空白を整えた。
  タスク空状態の湯気は、`trace` の残り幅が6%以下になったら描かないことで最後の
  「-」を消した。フォルダのチャット上部に他と同じ20ptの余白を足し、くわしく調べる
  画面は1つだけを実行中（書き込み中は4番目だけ）にして、残りは「このあと」にした。
  無料プランの時は「無料プランに戻す」を出さない。
- オーロラは朝やけの色（Light `#F8B488 #F0A3AE #FCD8A0 #CDB9E8`、Dark
  `#874736 #733853 #966A33 #443F73`）にし、シェーダーを下から上へ反転した。
  高さ・速さ・動きの値は変えていない。旧ブルーの初期パレットだけを、他の値を
  触っていない場合に限って読み込み時に新色へ移行する（`migrateLegacyPalette`）。
  オーロラ表示中だけ `memoraAuroraActive` を立て、質問欄の薄い文字、タブ・切り替えの
  未選択の印、答えの下の補足や出典を `textPrimary` にし、消えたら灰色へ戻す。
  `RootTabCollapsingFrost` はオーロラ表示中だけ地の色を弱め、キーボードの
  セーフエリアは保ったまま下から出す。報告書と README、推奨設定JSONを更新した。
- ダークはスイッチのオンを `#8C8C8C` にし、ルートの `SwitchToggleStyle` と
  各画面の直接指定で揃えた。窓の表示と明るさ設定の変更で全ウィンドウの
  `overrideUserInterfaceStyle` を更新し、通知・確認の窓も画面と揃うようにした。
  白いボタンの中の回る印は `actionLabel`、タスクの日付ピッカーは固定の濃い灰色の
  `swipeAction`、チームの「自分のみ」は押した時の文字を `actionLabel` にした。

### 検証

- **ビルド**: Debug `1798471559740-0907A7F0`、Release `1798471843901-8D40D346` を iOS Simulator 向けにビルドし、両方成功（既知の AppIntents metadata warning 1件のみ）。
- **ホスト/静的**: `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-final-6` は **35/35スイート合格**（next-generation の OpenUI 型検査、最適化、録音、視覚回帰、用語、安全、適応要約、設計検査を含む）。`run-native-polish-checks.sh` は blocker 0（UI warnings 36、accepted exceptions 69、copy 0、layout warnings 40、generation 0）。`test_visual_regression.py` 4/4、`dark_control_contrast.py` は171枚のダーク基準ですべて合格。
- **E2E（Debug ビルド、専用シミュレーター、有料AIなし）**: 最終 Debug ビルドで `root-tab-navigation.e2e.ts` **11/11**（440pt）、`review-fixes.e2e.ts` **5/5**（393pt）、`screen-polish.e2e.ts` **6/6**（440pt）、`people-management.e2e.ts` **1/1**（375pt）、`folder-deletion-integrity.e2e.ts` **1/1**（440pt）、`visual-regression-added.e2e.ts` のファイル種類・同意・追加画面・マイク許可 **各1/1**（393pt）が合格。`experience-polish.e2e.ts` は 9件中8件合格後、空の会話で意図的に隠れる「新しいチャット」を待っていた stale な期待を「履歴」に直し、残り1件も合格。`visual-regression.e2e.ts` と `visual-regression-states.e2e.ts` の計7件は 375/393/440pt で取得・合格（日誌・仕事・調査・設定の1件は期待値修正後に各幅で再実行して合格）。本文フォーカス修正後の Debug ビルドで `qa-note-compose` を含む追加画面の取得が通り、最後の表示に影響しない修正後もマイク許可の Light/Dark を最終ビルドで再取得した。
- **視覚回帰**: ベースラインは 375pt 84枚、393pt 174枚、440pt 84枚の計 **342枚**。新規10枚（`qa-cloud-consent-*`、`qa-file-icons-{library,folder,artifacts,attachment}-*`、いずれも393ptのLight/Dark）を追加し、変更した既存251枚を外部取得画像と1枚ずつ照合して更新。`visual_regression.py compare --capture 375=... --capture 393=... --capture 440=...` は **342/342合格**（failed 0、skipped 0）。`test_visual_regression.py` 4/4、`dark_control_contrast.py` は171枚のダーク基準すべて合格。取得画像は `.e2e/` に残し、Git には基準 PNG と manifest だけを置いた。
- **Full E2E**: 最終ビルドでの84ファイル191テスト一括実行は `Not Run`（時間・実行構成の制約）。上記の対象E2Eと視覚回帰を最終ビルドで確認した。前日までの Full E2E 実績は過去の検証節に残してあり、今回の結果としては扱わない。
- **境界**: 実機のマイク・音声・触覚・Liquid Glass 実挙動・VoiceOver 実読み上げ・実IME・Face ID・発熱/電池は `Device Pending`。実LLM・有料API・実アカウント/OAuth・課金・Office実描画は `Not Run`。シミュレーターの結果はこれらを証明しない。


## 2026-12-31 Memora 直すリスト（新しい版）

Reviewer: OpenCode with the configured DeepSeek model on `main` (base `33c051a3`).

### 判断と実装

- 参照画像は形・余白・色・文字の大きさの見本とし、文章の指示を優先した。指定の21枚の動く絵は線・時間・動きを変えず `memora-live-moments.json` から読み、12の録音機状態・4つの待つ画面・5つの日の絵に割り当てた。
- 一覧は1つの `NoteListRow` にそろえ、指定の灰色と状態の面（`#1A1A1A/#F5F5F5`, `#6E6E6E/#A3A3A3`, `#EAEAEA/#3A3A3A`, `#666666/#A3A3A3`）を使った。日付は表示時に付けて保存名を書き換えず、読み上げは元の名前のまま。行内の要素間は4ptグリッドに合わせて4ptにした（見本の2ptとの差）。
- Home とすべてのノートは `List` のネイティブスワイプ、すべてのファイル/未分類とフォルダ内は `MemoraSwipeRow` で右選択・左削除をそろえた。タップと競合しないよう、カスタム行は `onTapGesture` と VoiceOver のボタン相当アクションにした。人のページと検索結果は長押し/VoiceOver の選択までで、スワイプは入れていない。
- カバーの上のバーは表紙が見えている間は色を塗らず透明にし、表紙を上まで見せた。濃い表紙では `toolbarColorScheme` で時計と電池を白にしたが、実機での確認はできていない（`Device Pending`）。入力欄の文脈はノートのズームが広がり終わってから切り替える。
- 質問カードは指定の薄い灰色のピル1種類にし、1回で送信、回答中/書きかけ時は無効、同意・拒否は既存経路を通す。Ask AI の動き確認画面にあった入力欄下の無地の面を外した。本番 Ask AI を実機で答えている間に最下部まで続くかは `Device Pending`。
- 依頼どおり、要約の新しい見せ方・共有・人のページの作り直し・複数ノートからの人物まとめは今回の対象外。人の概要は「直近のノートから」のままその場で開く。項目20と項目8の実機確認、人のページ/検索のスワイプは未完了として残した。

### 検証

- Debug `1798653498804-FD5BE0AD` / Release `1798653847693-7E08DCD5`、`bitrig preview -platform iOS` 成功。
- ホスト `run-quality-checks.sh --output-dir /private/var/folders/kn/pl6b3wk524g4lzd0l9nvg3c00000gn/T/opencode/quality-fix-final4-1798655168` は **38/38 スイート合格（exit 0）**、`run-native-polish-checks.sh` blocker 0、`test_design_consistency.py` 12/12、`check-motion-policy.py` 合格。`test_visual_regression.py` 6/6、`dark_control_contrast.py` 400枚合格。
- E2E（最終 Debug、440pt 専用シミュレーター、有料AIなし）: `fix-list` **6/6**、`next-kit` **7/7**、`task-voice` **6/6**、`recording-lifecycle` **3/3**、`cloud-consent` **1/1**。バックアップ書き出し/復元は next-kit と task-voice で確認。全E2E一括は **Not Run**。
- 視覚: 440pt Light/Darkで新規58枚＋既存更新36枚＝94 PNG（manifest 800枚）。古い375/393ptの全基準比較は **Not Run**。取得画像は `.e2e/` に残し、Git には基準 PNG と manifest だけを置いた。
- 境界: 実機の時計/電池・本番 Ask AI の最下部・声/触覚/Liquid Glass/VoiceOver実読み上げ/IME/発熱/電池は `Device Pending`。有料AI・実LLM・実アカウント/OAuth・課金・Office実描画は `Not Run`。シミュレーターの結果は実機の結果ではない。


## 2026-12-31 Memora 直しの仕上げ

- `直しの仕上げ.patch` を適用し、13項目を確認した。アプリの型修正なしで Debug `1798667723915-C5EBE3FB` / Release `1798668967078-C0A827C3` が成功、`bitrig preview -platform iOS` 成功。
- 視覚の判断: 選択行は `memoraZoomSource` に選択色を渡して単一の面にした（`qa-fix-select` Light/Darkを確認）。ボタンなしの予定カードは絵を右下に重ね、下の空きを詰めた（`qa-fix-calendar-ended` / `off` を確認）。タスクの止まる見出しは画面色の不透明面＋短い下端のぼかしにし、下の行の字が見出しに重ならないことを `qa-fix-tasks-scrolled` で確認した。`qa-fix-calendar-next` は「明日 10:00」と「準備を見る」を確認した。
- 動作: 宿題4件、停止理由、日付、リネーム保持、斜めスワイプ復帰、開いている行のタップ閉じを `fix-list.e2e.ts` 7/7と `task-voice.e2e.ts` 6/6で確認。ホストは `run-quality-checks.sh` 38/38、`test_sidebar_brand_assets.py` 9/9、デザイン整合12/12、モーション方針合格、視覚ガード6/6、ダーク基準400枚合格。
- 境界: 有料AI・実機・指示外のE2Eは未実行。シミュレーターの結果は実機の結果ではない。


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

- キットの `まとめて直す.patch` と見本5枚（資料・サイドメニュー・上下のぼかし・追加機能・録音とAskAI）を順に確認し、0→1→2→3で適用して画面を確認した。サイドメニューは文字行・フォルダ色タグ・人の顔・チャット履歴・最近なしの構成で、上下のぼかし・資料・追加機能・録音/AskAIの見本に沿うことを440pt Light/Dark取得画像で確認した。フェーズ0のノート戻り（ボタン・全端スワイプ・キャンセル）、タブ復元、引き出しのLight/Darkと移動、フェーズ2の要約指示の外部送信表示・保護ノート・続き質問カード・文字起こし検索/修正シート・録音キーボード/AXも実機相当のシミュレーター操作で確認した。
- オープンAI文字起こしは `gpt-transcribe` を既定にし `whisper-1` を1切替の裏に残した。公式ドキュメントは `gpt-transcribe` が時刻を返さず `{text, languages:[{code}]}`、`response_format` は JSON/text、ファイル25MB・対応形式・`keywords[]`禁止文字・`languages[]`と`language`併用不可・旧モデル終了予定を確認し、実装は最大20秒の声の切れ目窓・最大3並列・全窓成功必須・窓ごとの同意確認にした。話者分離は出力にないため `話者`・不確実のまま。実ネットワーク・実キーは未検証。
- 6ファイル（HomeView/LibraryView/SpaceDetailView/AIComposerBar/MeetingDetailView/MemoraModel+AI）を各700行以内の同型extensionへ1つずつ分割し、分割前後の440pt比較で主要画面差分0（AskAI/Composerのカーソル・アニメーション微小差0.002以下）を確認した。見た目・挙動の変更はなし。区切りを越えるため、`MeetingDetailView` の検索を閉じる時の安全な Binding 修正だけを同じコミットに含めた。
- 検証: 最終 Debug `1798755353357-454D66E0` / Release `1798758531839-8CA94CB7`、`run-design-refresh-checks.sh` 合格、最終 `run-quality-checks.sh --output-dir /private/tmp/opencode/quality-matome-final3` は **42/42スイート合格（exit 0）**。440pt Light/Dark取得は `.e2e/matome-samples-capture4`、`.e2e/matome-p31-probe2`、`.e2e/matome-correction-probe4`、`.e2e/matome-p0-probe6`、`.e2e/matome-p2-probe4` に保持（Git外）。E2Eの `folder-overview` 2件目は同じ `folder.workspace.navTitle` で2回失敗し未修正で記録、`edge-back-gesture`/`sidebar-glass` は旧期待、`sidebar symbol`/`recording-power` は更新後1/1合格。
- 境界: 実機のマイクの話し言葉・触覚・Liquid Glass・VoiceOver実読み上げ・IME・Face ID・発熱/電池・`gpt-transcribe`実ネットワーク・実カレンダー通知・有料AI/実LLM/実サービスは `Device Pending` / `Not Run`。全E2E一括・全視覚基準一括比較は `Not Run`。シミュレーターの結果は実機の結果ではない。
