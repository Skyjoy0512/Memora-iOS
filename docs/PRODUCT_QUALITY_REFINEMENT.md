# Memora Product Quality & Intelligence Refinement — 2026-12-15

Final progress record for the product-quality pass. Status labels are literal:
**Verified** (checked and passed), **Implemented** (code exists, E2E not
verified), **Blocked** (external dependency missing), **Not Run**, **Failed**.

- Base branch: `main`
- Base commit: `58fa667b40e32126edbd2b69a16ee03698ab8e2c`
- Model actually used: `opencode-go/deepseek-v4.1-flash` (provided by this
  OpenCode session; no model switch)
- Workflow: direct on `main`; no branches, worktrees, reset, rebase or force-push
- No user data, paid model call, or external upload was used for validation.
  Simulator fixtures are the existing synthetic sample records.

## 1. Status overview

| ID | Priority | Task | Implementation | Verification | Commit |
|---|---|---|---|---|---|
| P0-01 | P0 | Transcript speaker/timestamp alignment and long timestamps | Done | **Verified** simulator + host | see §9 |
| P0-02 | P0 | Detail pinned tabs: continuous system bar material | Done | **Verified** simulator light/dark + host | see §9 |
| P0-03 | P0 | Evaluation modes, cross-model report, dataset coverage | Done (offline) | **Verified** offline; live **Blocked** | see §9 |
| P0-04 | P0 | Explicit Bridge cancel reasons, state guards, legacy cleanup, source operation persistence | Done | **Implemented + host Verified**; live second Mac **Not Run** | see §9 |
| P0-05 | P0 | Security/release readiness and secret scan | Done audit/tooling | **Verified** local working tree + Git history; external auth **Blocked** | see §9 |
| P1-01 | P1 | HomeMinutes date identity across years/timezones | Done | **Verified** host tests | see §9 |
| P1-02 | P1 | 50,000-record stress + SwiftUI hot-path review | Done | **Verified** host; device **Not Run** | see §9 |
| P1-03 | P1 | Completion race, one-shot fades, launch accessibility, motion policy | Done | **Verified** static/host; OS-level Reduce Motion recording **Not Run** | see §9 |
| P1-04 | P1 | Independent second AI slop audit | Done | **Verified** detector + manual review | see §9 |
| P1-05 | P1 | E2E scenario evidence and final regression | Done available scope | **Verified** host/simulator evidence; touch E2E **Blocked** by toolchain | see §9 |

## 2. Phase 1 — Detail reading surface

### 2.1 Transcript metadata alignment

**Finding (P0-01):** the editable speaker label used a 44 pt centered button
box while the seekable timestamp used a top-aligned 44 pt box. Their baselines
differed; non-seekable/plain states did not reserve the same box, and
`MeetingTranscriptContent` passed a fixed 42 pt width that cannot hold
`H:MM:SS`.

**Root fix:**

- `App/TranscriptSegmentText.swift` now uses one shared vertical slot contract
  for both time and speaker: both states (button and plain text) use a
  minimum-height `MemoraSpacing.touchTarget` (44 pt) `VStack`/`HStack` slot with
  centered label and explicit leading alignment. Text is centered inside the
  hit target instead of padding the glyphs.
- The transcript metadata row remains the existing two-column placement: fixed
  leading time column plus trailing speaker/body column. The body column fills
  remaining width and the speaker label wraps long names vertically.
- The time is single-line monospaced digits. The timestamp column width is
  computed once per transcript from `TranscriptTimeMetrics` and scaled with
  `@ScaledMetric(relativeTo: .caption)`: 44 pt compact or 60 pt extended when
  duration or any segment/endTime crosses 3,600 seconds. Every row in a
  recording shares that width, so changing digits never moves the body or
  speaker; 59:58, 1:00:00, 1:01:01 and 100:00:00 all fit without wrapping.
- At accessibility text sizes the row stacks vertically with the same target
  slots; no fixed width is applied there.
- Highlighting remains a background fill only, with no layout change; speaker
  edit, seek/play, inline transcript editing, readable text toggle, search and
  citation focus call sites are unchanged.

**Files:** `App/TranscriptSegmentText.swift`,
`App/MeetingTranscriptContent.swift`, `App/TranscriptTimeMetrics.swift`.

**Tests:** `tools/checks/TranscriptTimeMetricsChecks.swift`,
`tools/checks/test_detail_presentation.py`.

### 2.2 Pinned detail tabs and translucent header

**Finding (P0-02):** `MeetingDetailView` pinned `MemoraSectionPicker` with an
opaque `MemoraPalette.background`. The system navigation bar used its scroll
material, so scrolled content hard-clipped at the tab strip instead of passing
behind one continuous header. This was verified on the baseline recording
(`before-pinned-light.png`, `before-pinned-dark.png`).

**Root fix:**

- Kept the existing `LazyVStack(pinnedViews: [.sectionHeaders])`, tab shape,
  selection indicator, picker, fonts and margins.
- Replaced the opaque header fill with the system `bar` material
  (`Rectangle().fill(.bar)`) extended horizontally by the screen margin. The
  system material matches the navigation bar's light/dark appearance and
  automatically honors Reduce Transparency; no custom blur, opacity slider,
  shadow, extra material, safe-area ignore or Liquid Glass replacement was
  added.
- The header remains the sole pinned header in detail screens. `DocumentDetailView`
  and `ProjectSourceDetailView` have no pinned strip; their native navigation
  bar over the single opaque reading background was audited and left unchanged.
- Scroll state uses the existing native; no per-frame offset monitoring or
  whole-screen redraw was introduced.

**Files:** `App/MeetingDetailView.swift`.

**Evidence (simulator, 50 ms frames):** `before-scroll.mp4` and
`after-scroll.mp4` record the real ScrollView through root reveal, transcript
selection, and the complete scroll motion. In after frames the content passes
behind both the navigation bar and pinned tabs as one material; the light/dark
pinned states show no opaque strip or content clipping. Baseline and after
screenshots are under `docs/native-polish/detail-refinement/`.

### 2.3 Detail audit and verification matrix

- 375 pt (small class): light and dark pinned header, long transcript top and
  pinned states, AX XXXL detail header. `after-pinned-light.png`,
  `after-pinned-dark.png`, `after-transcript-long-light.png`,
  `after-transcript-long-pinned-light.png`, `after-transcript-long-ax-light.png`.
  Side-by-side comparisons: `before-after-pinned-light.png` and
  `before-after-pinned-dark.png`.
- 393 pt (standard): `after-pinned-light-393.png`.
- 440 pt (large): `after-transcript-long-pinned-440.png` (header reaches its
  natural position; all four long rows fit above the composer).
- Long timestamp evidence: `after-transcript-long-pinned-light.png` shows
  `59:58`, `1:00:00`, `1:01:01`, `100:00:00` with a long speaker name and an
  uncertain speaker row, no wrapping, clipping, or body shift.
- Baseline evidence: `before-transcript-light.png`, `before-pinned-light.png`,
  `before-pinned-dark.png`, `before-scroll.mp4`.
- Touch E2E automation (`e2e`/agent-device XCTest runner) is **Blocked** by the
  host's Xcode 27.3 / CoreSimulator framework version mismatch; simulator
  evidence was produced with `simctl` launches/recordings and DEBUG-only
  preview/scroll hooks (never compiled into Release). The video is a
  programmatic ScrollView animation, not a finger gesture; touch feel still
  needs real-device or working XCTest validation.
- Reduce Transparency OS toggle, VoiceOver and physical device verification:
  **Not Run**. The system `bar` material is used specifically so the OS owns
  transparency adaptation; Reduce Motion and layout static checks pass.

## 3. Phase 2 — Intelligence quality

- Existing prompts were audited: `SummaryPrompt` already forbids empty
  headings, forced minimum sections/lines, inferred facts, withdrawn decisions,
  and asks for adaptive composition based on content; `ReadabilityGuide` forbids
  empty set phrases and speculative causality; `AIAnswerPrompt` separates
  reference data from instructions and requires `不明` when evidence is absent.
  No rewrite or model-specific fork was added.
- `tools/evaluation/evaluation_modes.py` makes the five modes explicit:
  `offline-fixture`, `live-model`, `cross-model`, `regression`, `performance`.
  It is read-only (no credentials, sockets, or model calls) and reports which
  grants/artifacts are missing. Live/cross-model require the reviewed grant,
  independently enforced spend guard, and dedicated evaluation key; offline
  fixture never needs network.
- `summary_report.py` now supports `--mode paired-regression` (default,
  unchanged) and `--mode cross-model`. Cross-model allows provider/model/
  endpoint differences across baseline and candidate while keeping source,
  instruction, reasoning, output budget, dataset/prompt revisions and
  measurement kind fixed and never mixing providers within one cohort. It still
  refuses mock/unknown measurements, missing human annotations, missing metrics
  and enables no automatic adoption.
- Generation fixture extended from 13 to 18 cases with technical discussion,
  no-decision meeting, unclear transcript, cross-source question and
  past-meeting comparison. Existing gold fixtures (26), project search quality
  (28 queries), memory retrieval (11 cases), and pinned J-MeetEval subset (197
  records / 16 categories) cover the remaining requested source types; coverage
  is mapped in `tools/evaluation/README.md`.
- Offline verification: 35 evaluation unit tests passed (including 5 new mode
  tests and the new cross-model report test), generation audit 18/18 no
  failures. Earlier real-run artifacts and native orchestration drivers remain
  required for live comparison; **real-model execution is Blocked** without an
  approved key/budget and is not reported as verified model quality.

## 4. Phase 3 — Bridge reliability

- **Explicit cancellation reasons:** added `BridgeCancelReason` with
  `userCancelled`, `backgroundSuspended`, `contextRevoked`, `superseded`,
  `appTerminated`, `timeout`, `transportFailure` and a delete/retain policy.
  `BridgeCancellationRegistry` carries the caller's reason by operation ID
  (normalized, TTL 1 h, capped 256). `BridgeJobRunner` no longer reads
  `UIApplication.applicationState` to guess intent; it uses the recorded reason
  and falls back to an explicit user stop only when unmarked.
- **Call-site intent:** Ask AI stop marks `userCancelled`; new-ask replacement
  marks `superseded`; summary deletion/context revocation marks
  `contextRevoked`; background expiry marks `backgroundSuspended`; interrupted
  summary cancellation marks `appTerminated`; timeout cancels remote cleanup.
  Each new operation clears any stale registration before running, so parallel
  summary parts sharing one operation ID observe the same cancellation intent.
- **State machine:** added `BridgeJobState` with all nine named states and
  `BridgeJobLifecycle.allows(from:to:)`. Terminal states (completed/failed/
  cancelled/expired) cannot return to running; cancel-requested cannot complete;
  invalid transitions leave the record unchanged. `BridgeJobRecord` stores the
  typed state, schema version, operation ID and cancel reason, with guarded
  `transition(to:reason:at:)`.
- **Relaunch inference:** `BridgeJobStore.reconcileAfterRelaunch()` marks
  in-flight v2 records suspended with `appTerminated` on a new process, while
  preserving existing background suspension and skipping legacy records. The
  app calls it once during `MemoraApp.init`.
- **Operation identity and double-billing avoidance:** meeting summary uses the
  persisted pending job ID; source summary now persists
  `summaryOperationID` and `summaryOperationConfiguration` on `ProjectSource`,
  checked against source reference/template/model/baseURL before reuse, so a
  manual retry after interruption resumes the same Bridge job when conditions
  still match and a new job when they changed. Terminal outcomes clear the
  fields; cancellation leaves recovery to persist/resume safely. Ask AI uses its
  per-send request ID.
- **Legacy v1/v2 cleanup:** new records write `schemaVersion = 2`; records from
  the old key scheme (`schemaVersion == nil`) are detected and their remote work
  is deleted once per base URL (terminal legacy records only removed locally),
  with `not_found` treated as already gone. No existing data is blindly wiped;
  records that fail cleanup remain for the next authenticated attempt.
- **Cleanup and reachability:** cancellation cleanup handles
  `cancelRequested` and timeout-`expired` records, is scoped by base URL, removes
  `not_found` entries, and uses the same transition guards.
- **Verification:** `BridgeJobLifecycleChecks` covers all states, transition
  guards, terminal lock, cancel policy, bounded registry, legacy and cleanup
  predicates. `BridgeJobStoreChecks` covers SQLite reopen, relaunch suspension,
  legacy boundary and terminal expiry. `run-bridge-snapshot-checks.py`,
  `run-cloud-session-checks.sh`, and later full suite results are recorded in
  §8. Live second-Mac cancel/disconnect/restart validation remains **Not Run**;
  host tests are mocks/fixtures, not a live Mac claim.

## 5. Phase 4 — Security and release readiness

- Installed gitleaks `8.30.1` locally and added `.gitleaks.toml` with default
  rules plus narrow reviewed allowlists for the fixture phrase `secret-free GET`
  and hash-manifest filenames that triggered generic-api-key false positives.
  `run-leak-scan.sh` now uses the config and scans both the working directory
  and Git history when pointed at the repository root (redacted output).
- **Result:** working tree scan 85.43 MB and history scan 1,477 commits /
  36.87 MB both **no leaks found**. Reviewed prior history hits for `sk-ant-`:
  they are the detection regex in a check script and an ellipsis placeholder in
  a UI provider label, not credentials; no secret value is printed or rotated.
  The pull-request workflow now installs the pinned gitleaks 8.30.1 Linux
  release with SHA-256 verification before running the same script and includes
  `.gitleaks.toml` in its path filter. The GitHub Actions workflow itself was
  not executed in this local environment (**Not Run**); the local working-tree
  and history scans are the verified evidence.
- Auth/boundary audit: Apple sign-in stores only local returned identity; Google
  shows an explicit not-connected notice; e-mail/cloud account remain blocked;
  Keychain uses `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`; Bridge pairing
  token is keychain-backed; API keys and refresh tokens are keychain items;
  MCP/Gmail/Notion tokens are read through keychain closures and rechecked at
  execution; no placeholder account is created.
- AI boundary audit: `ReadabilityGuide`, `SummaryPrompt`, `AIAnswerPrompt`, and
  Bridge security preamble treat external content as data; permission checks
  (`RecordAccessPolicy`) are independent of prompt text; summary parser still
  validates evidence IDs/quotes; fixture `injection` and existing prompt/
  privacy checks remain in the full suite. No new external data collection or
  upload was introduced. Device-only auth flows remain **Blocked** for missing
  Apple/Google/Firebase capabilities, as previously recorded.

## 6. Phase 5 — Long-term scalability

### 6.1 Date-aware Home grouping

- `HomeMinuteGroup` identity is now the calendar `startOfDay` `Date`, not the
  display title. Internal recent/past dictionaries and cache use that day key.
- Titles for the current year preserve the approved `M月d日（E）` design; dates
  outside the current year include `yyyy年` so archives cannot merge or confuse
  different years. Weekday/month/day reuse `Calendar` components and cached
  values; no per-row `DateFormatter` allocation.
- Checks cover different years with the same month/day/weekday (2026 vs 2015),
  year boundary, leap day, timezone split for the same instant, same-day 500
  records preserving order, exact 20-record page boundary, recent-first/paging
  and full-search behavior. `HomeMinutesChecks` passed.

### 6.2 Benchmark results (host Swift -O, fixed date/IDs)

`CollectionPerformanceChecks` was extended to 50,000 records (0/10/100/1,000/
5,000/10,000/50,000). 1,000 and below use 21 samples, larger sizes 5 samples,
median. This is host CPU grouping, not iPhone scroll/render performance.

| Records | Before (previous algorithm, ja_JP) | Final (ja_JP) | Final (en_US) |
|---:|---:|---:|---:|
| 10 | 0.034 ms | 0.014 ms | 0.017 ms |
| 100 | 0.912 ms | 0.116 ms | 0.136 ms |
| 1,000 | 58.676 ms | 0.933 ms | 0.987 ms |
| 5,000 | 594.571 ms | 4.641 ms | 4.829 ms |
| 10,000 | 1,422.880 ms | 9.465 ms | 9.455 ms |
| 50,000 | not measured before (stress only) | 48.531 ms | 48.800 ms |
| Paged 10,000 | 0.069 ms | 0.020 ms | 0.020 ms |

The old before column is the prior recorded baseline on the same fixture shape;
final values are the fresh 2026-12-15 run after date identity fix. Ranking parity
through 1,000 remains exact. Bridge's 5,000-item sync cap was not changed.

### 6.3 SwiftUI hot-path review

- Home uses `List` with sectioned `LazyVStack` content and computes grouping once
  before rendering; Library uses lazy stacks for folder/file lists; forms and
  menus that the detector flags as `unvirtualized-list` remain bounded
  (`unvirtualized-list` findings unchanged at 22 accepted warnings).
- `DateFormatter` creation is centralized in `MemoraFormat` static formatters or
  non-UI parsing; no new per-row formatter. Search/grouping computations were
  reviewed; no change made where measured cost is negligible or fixture is
  bounded. No new `Task.sleep` or decorative task loops were added to views.
- Remaining device-level taps: launch/scroll/hitch/memory/thermal traces on
  physical iPhone are **Not Run**; host benchmark cannot substitute for them.

## 7. Phase 6 — Motion & interaction polish

- Kept `MemoraMotion` as the single source: entrance 240 ms, tab 160 ms, reading
  180 ms, empty state 200 ms, completion 220 ms + 4 pt, interactive spring.
- Fixed `MemoraCompletionReveal` cancellation race: generation token guards the
  deferred reveal; `onAppear` restores visible when no task is pending;
  `onDisappear` cancels and restores `isVisible = true` so a tab switch, pop, or
  rotation cannot leave a retained summary at opacity 0. Reduce Motion cancels
  and shows the final state immediately.
- Added Reduce Motion restoration in appear/reading/empty-state modifiers and
  root accessibility hiding while the splash has not revealed the root
  (`ContentView`).
- Verified static policy checks (one-shot rules, opacity-only tab/reading
  blocks, root offset gating, completion generation/restore, no per-row index
  animation) and existing motion/loading harness. No fade re-fire was introduced
  on tab reselect, background return, size/appearance changes, or content
  updates (state is one-shot per view identity; no new per-row triggers).
- Launch: retained the existing approved splash hand-off (splash fades after
  1.12 s; root/reveal starts with its fade, no additional wait introduced).
  Earlier simulator launch evidence remains under `docs/native-polish/motion/`.
  Cold/Warm physical-device timing and OS-level Reduce Motion/Transparency
  recording are **Not Run**; code/static checks only.

## 8. Phase 7–9 — Second slop audit, E2E, final verification

### Second slop audit

- Detector: `bash tools/checks/run-anti-slop-checks.sh` exits 0; **100 findings,
  0 blockers, 25 warnings, 75 accepted exceptions** on the latest source.
  Each accepted category was re-read rather than inherited blindly: export/
  poster fixed type, live status dots, intentional camera/splash full-bleed,
  one shared glass primitive, and bounded forms/menus remain the only
  exceptions. No new unvirtualized record list was introduced.
- Manual runtime review found and fixed issues the detector did not catch:
  baseline speaker/timestamp baseline drift and long-time clipping; opaque
  pinned tab strip cutting content; 100-hour timestamp fit/tight column;
  completion reveal cancellation invisibility; cross-year Home title collision
  and page behavior. No approved Figma/Hero/Liquid Glass/composer redesign was
  made. Remaining visual proposals are listed in final report (e.g. device
  motion timing), not silently applied.
- Copy audit: 2,633 strings, 0 blockers, 0 warnings, 10 advisory (same accepted
  advisory hits). No new UI strings required shortening; new Bridge/evaluation
  text is internal commentary, not user-facing marketing copy.

### E2E scenarios (available tools)

| Scenario | Evidence | Status |
|---|---|---|
| H Detail open → summary/transcript → fixed header scroll → long timestamps | Simulator pinned light/dark, 393/440, long timestamps, before/after scroll video, host layout checks; DEBUG programmatic scroll | **Verified** visual/host; touch gesture **Not Run** due XCTest/CoreSimulator mismatch |
| A Recording → save → transcript → summary → reading/folder | Existing full host regression (capture processing, migration, summary pipeline, undo/backup) and prior simulator screenshots; real recording/device not re-run | **Verified** host; real capture **Not Run** |
| B External source intake | Existing next-generation source/Web/PDF/YouTube/Office checks and UI tests; real web/network not run | **Verified** host fixtures; real network **Not Run** |
| C Regular meeting history / past decisions | Gold `superseded-assignment`, `retraction`, `changing-discussion`, project longitudinal/hybrid checks, new `past-comparison` fixture | **Verified** offline/host; real model **Blocked** |
| D Note editing/AI edit/draft | Existing composer/draft/undo/backup suites; design tests; no UI redesign | **Verified** host; device keyboard **Not Run** |
| E Bridge pairing/model/job/resume | Bridge Node 29/29, snapshot/MCP checks, new lifecycle/store checks | **Verified** mock/host; live second Mac/iPhone **Not Run** |
| F Long-term data | HomeMinutes 0–50,000 host benchmark, date/timezone checks, scalability checks, performance suite | **Verified** host; device scroll **Not Run** |
| G Interruption/restart | Existing backup/restore/undo/rollback/record-store checks; Bridge relaunch suspension test | **Verified** host fixtures; physical kill/relaunch **Not Run** |
| H Reading/playback/edit/citation | Host transcript/editor/privacy/parser checks and simulator detail screenshots/video | **Verified** host/simulator visual; live playback/device **Not Run** |

### Verification status (machine results)

Final full quality suite passed 12/12 with exit 0; final Debug and Release
simulator builds succeeded; design-refresh checks, anti-slop, copy, responsive,
native-polish, Bridge, evaluation offline tests, secret scan and performance
runs passed. Full commands, counts and host/simulator boundaries are in §10;
commit records are in §11.

## 9. Blocked / Not Run (explicit)

- Live-model summary quality, token/cost/latency comparison: **Blocked** (no
  approved provider key/budget; no keys read from user config). The runner and
  mode contract are ready but did not execute a paid request.
- External auth (Apple provisioning on device, Google/email/Firebase/cloud
  account): **Blocked** by missing credentials/capabilities; no placeholder
  account created.
- Live Bridge second Mac, physical iPhone disconnect/resume, Bridge server
  restart with real agent: **Not Run**. Host fixtures cover state/cleanup only.
- Physical iPhone Release performance/launch/scroll/backplate memory/thermal and
  VoiceOver/real keyboard: **Not Run**.
- OS-level Reduce Motion/Reduce Transparency toggle recording: **Not Run**;
  static Reduce Motion policy passes and system `bar` material owns Reduce
  Transparency adaptation.
- Automated XCTest/e2e touch runner: **Blocked** by local Xcode 27.3 vs
  CoreSimulator 1174.21.0 mismatch; simulator evidence used direct `simctl`
  launch/screenshot/recordVideo plus DEBUG-only preview hooks.
- GitHub Actions workflow run with pinned gitleaks install: **Not Run** locally;
  local scan **Verified** 0 findings (tree + history).

## 10. Final verification

All results below are from the final working tree at snapshot SHA-256
`87ed525e17711bd91973b4394766d718462d8c03d47f434a06ff3fbe23c220a4`
(4,714 files under `App`, `Shared`, `tools/checks`, `tools/evaluation`,
`tests`). Host/simulator boundaries remain as stated in §9.

- **Full quality suite — Verified:** `bash tools/checks/run-quality-checks.sh
  --output-dir /tmp/memora-refine-quality-final` exited 0 with all 12 suites
  passed: `live-feature`, `summary-planning`, `summary-evaluation`,
  `next-generation`, `design-refresh`, `background-summary`,
  `summary-reliability`, `adaptive-summary`, `adaptive-summary-quality`,
  `composer-layout`, `optimization`, `performance-contracts`. Every suite
  recorded the same source snapshot hash.
- **Final builds — Verified (simulator builds only):** `bitrig build
  -configuration Debug -destination 'generic/platform=iOS Simulator'` and the
  matching Release build each succeeded with one warning (the existing Widget
  AppExtension metadata warning). No physical-device archive, provisioning or
  install was run.
- **Detail/motion checks — Verified (host + simulator screenshots/video):**
  `run-design-refresh-checks.sh` exited 0 including
  `TranscriptTimeMetricsChecks`, `test_detail_presentation.py`, detail layout
  contracts and motion policy. Evidence screenshots and 50 ms frame review are
  under `docs/native-polish/detail-refinement/`; touch automation remains
  **Blocked** and programmatic scroll is not a finger gesture.
- **Evaluation — Verified offline; live Blocked:** 35 unit tests under
  `tools/evaluation/tests` passed in the local venv; generation quality audit
  reported 18 fixture cases / 0 failures; native seven-way orchestration,
  SSE, SQLite and budget/timeout checks passed with mock inference and zero
  external API requests. No paid model was called.
- **Bridge — Verified host/mock; live Not Run:** `run-bridge-snapshot-checks.py`
  exited 0 with 12 production snapshots verified through MCP responses,
  `BridgeJobLifecycleChecks` (nine states/guards/cancel policy/registry/legacy
  predicates), `BridgeJobStoreChecks` (real SQLite reopen, relaunch suspension,
  legacy boundary, terminal expiry); `run-source-summary-checks.sh`,
  `run-background-summary-job-checks.sh`, `run-undo-restoration-checks.py` also
  passed after adding the cancellation registry and persisted operation resume
  coverage.
- **Security/leak scan — Verified locally:** `run-leak-scan.sh` exited 0 with
  gitleaks 8.30.1: working tree 85.65 MB **no leaks found**, Git history 1,477
  commits / 36.87 MB **no leaks found**. Pinned CI install exists in the
  workflow but the GitHub Actions run itself is **Not Run** locally.
- **UI audits — Verified static/host:** anti-slop/native-polish detector 100
  findings, 0 blockers, 25 warnings, 75 recorded exceptions (no new
  unvirtualized record lists); Japanese copy audit 2,633 strings, 0 blockers,
  0 warnings, 10 advisory; responsive layout audit 0 blockers, 9 scale-effect
  warnings all reviewed as intentional/recorded; generation quality audit passed.
- **Scalability — Verified host:** `HomeMinutesChecks` (year/timezone/leap/
  500-same-day/page boundary) and `run-performance-checks.py` passed; 50k
  records median 48.531 ms ja_JP / 48.800 ms en_US, paged 10k 0.020 ms.
  Physical-device scroll/render/thermal traces are **Not Run**.
- **E2E/simulator evidence — Verified available scope:** detail before/after
  screenshots (375 light/dark, 393, 440, AX header, long timestamps) and
  before/after scroll MP4s are committed; automated touch runner remains
  **Blocked** by Xcode 27.3 / CoreSimulator framework mismatch. No offline,
  mock, simulator or host evidence is claimed as real-model, physical-device,
  VoiceOver or live second-Mac validation.

## 11. Git

- Work branch: `main`; base commit
  `58fa667b40e32126edbd2b69a16ee03698ab8e2c`.
- Work-unit commits:
  - `4a36adb0be4ba0f06f2205d0d8c59a4eb57e8f52` — Refine transcript alignment,
    pinned header material and reveal race (detail UI/motion, evidence and
    regression checks).
  - `26763c34e7ec6fca07bbf8f7fe70d867eca32a5a` — Make Bridge cancellation
    explicit and harden job recovery (cancel reasons, state guards, legacy
    cleanup, source operation persistence, host checks).
  - `83f5b07a69dca1c801a43e73e52141d9d031d62c` — Add explicit evaluation modes
    and cross-model reporting (mode contract, cross-model report, 18-case
    fixture, tests and docs).
  - `94e6036c261e9d42982edf5feddeda894f5c9eec` — Group Home minutes by calendar
    day and stress 50k records (date identity, tests, benchmark and docs).
  - `08372e04c3f61472af9dd01f922e7f92919b66dc` — Scan working tree and history
    for secrets in CI (gitleaks config, local script, pinned CI install).
- This final record commit contains `docs/PRODUCT_QUALITY_REFINEMENT.md`; its
  SHA is reported in the final handoff and in `git log`.
- Remote synchronization: `origin/main` and `github/main` are pushed to match
  local `main`; the working tree is clean after the final record commit.
