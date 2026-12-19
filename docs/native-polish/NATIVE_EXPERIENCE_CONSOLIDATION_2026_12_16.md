# Native Experience & Repository Consolidation — 2026-12-16

Model: `opencode-go/deepseek-v4.1-flash` (OpenCode, DeepSeek only).
Base commit: `752648cbc5b3f5f151a4b074c447c17dbbccbe65`.
Scope: native interaction/motion/haptics/performance/reading/accessibility
follow-up, documentation/assets consolidation, canonical Native Quality
standard, and verification on the available host (no paid API calls).

## Findings and fixes

| Finding | Root cause | Fix | Evidence |
| --- | --- | --- | --- |
| Global tap/swipe haptics fired on every touch, duplicating system controls | `GestureHapticsInstaller` added window-level tap/pan recognizers; `GlobalGestureFeedbackPolicy` signalled swipes at 44 pt | Retired both files and the ContentView background; semantic `InteractionFeedback` only, with user preference, active state, audio-capture guard and 90 ms debounce; drawer sends `.selection` only when its open state changes | `run-branch-integration-checks.sh`; `test_experience_presentation.py::test_haptics_are_semantic_and_recording_safe` |
| Drawer gesture had no axis lock, fixed 120 pt flick heuristic and no release velocity | Raw `DragGesture` translation compared to width and `predictedEndTranslation - translation` | Added `SidebarDrawerMotion` (axis lock, clamping, distance/projection settle, reversal, bounded spring velocity normalization) and wired `value.velocity` into `interpolatingSpring`; Reduce Motion still returns nil animation | `SidebarDrawerMotionChecks.swift`; design-refresh suite |
| Transcript active line used `transcript.last { timestamp <= currentTime }` on every playback tick | Linear scan in `ActiveSegmentTracker` | Added `TranscriptActiveSegmentIndex` min-tree: O(log n) query, exact legacy parity for duplicates, missing, unsorted, NaN, negative and infinite timestamps; index is built with content, not per tick | `TranscriptActiveSegmentChecks.swift` (1/3/8/24 h synthetic fixtures) |
| Timestamp column misaligned with wrapped multi-line speaker names | Outer row was top-aligned while time/speaker slots centered labels | Regular-size row uses `.firstTextBaseline`; accessibility sizes stack time above speaker; 44 pt targets and fixed time column retained | `test_detail_presentation.py`; compile checks |
| B — Flow visibility spread across per-screen Bool stacks; no Reduce Transparency/critical-thermal stop | `SearchView` repeated every modal flag; `IntelligenceMotionView` only checked Reduce Motion/low power; status-bar cover diverged | Centralized `MemoraModel.hasBlockingRootPresentation`; SearchView uses it; B — Flow stops under Reduce Transparency and critical thermal, caps 30 fps under low power/serious thermal. The root opaque status-bar strip was later removed globally, so there is no status-bar cover condition. | `test_intelligence_motion_presentation.py`; `IntelligenceMotionChecks.swift` |
| Home paging early-stop assumption was only indirectly tested | Existing tests checked counts but not exact paged prefix order | Added mixed recent/older and 0–50,000 paged-prefix equality assertions; documented newest-first contract | `HomeMinutesChecks.swift`; `CollectionPerformanceChecks.swift` |
| Documentation sprawl (1,432 files under docs; 53 root markdown files; AGENTS 665 lines) and duplicated/stale guidance | Historical plans/progress/validation reports and unreferenced media accumulated; quality rules repeated in AGENTS/DESIGN/domain docs | Created canonical `docs/NATIVE_QUALITY.md` (Native UI, Liquid Glass, Interaction, Motion, Haptics, Reading, Accessibility, Performance, Testing, Anti-Slop, UI DoD, references) and `docs/ARCHITECTURE.md`; shortened AGENTS to targeted shared rules; rewrote backlog/workflow log; deleted historical root reports and unreferenced old docs/media; moved protected security/audit evidence under `docs/security/` and `docs/figma-work/`; fixed all remaining relative links | Docs metrics below; broken-link scan = 0; `docs/QUALITY_TESTING.md` |

## Repository before/after

| Metric | Before | After |
| --- | ---: | ---: |
| Root markdown files | 53 (482,529 bytes) | 3 (`AGENTS.md`, `DESIGN.md`, `MCP.md`) |
| Documentation tree files | 1,432 (310 MiB) | 515 (~150 MiB; protected evidence retained; 917 removed, −64%) |
| Documentation markdown (root + `docs/`) | 53 root + 276 docs = 329 | 3 root + 85 docs = 88 |
| Repository tracked Markdown (incl. skills/resources) | 386 | 145 |
| AGENTS.md | 665 lines / 47,703 bytes (~11.9k tokens) | 149 lines / 9,232 bytes (~2.3k tokens) |
| Tracked documentation files removed | — | 917 files across old docs/root reports; historical content remains in Git history |
| Code removed | — | `App/GestureHapticsInstaller.swift` (67 lines), `App/GlobalGestureFeedbackPolicy.swift` (8 lines) |
| Canonical docs added | — | `docs/NATIVE_QUALITY.md` (20 KB), `docs/ARCHITECTURE.md` (8.6 KB) |
| Protected assets/docs kept | — | `App/Resources/` licenses, `docs/THIRD_PARTY.md`, `docs/brand/`, `docs/fixtures/`, `docs/security/`, `docs/native-polish/`, `docs/design-refresh/`, `docs/figma-work/` referenced evidence, `docs/adaptive-summary/`, `docs/LUCIDE_ICONS.md`, `docs/PRICING.md`, Figma/design evidence |

Historical material removed from the Git-managed tree remains available in Git
history; no user data, licences, security findings, contracts or referenced
approved evidence were deleted.

## Verification

| Surface | Result | Evidence |
| --- | --- | --- |
| Host quality suites (12) | **Verified**: 12/12 passed, exit 0, same source snapshot `64b9cd07…3805e` | `tools/checks/run-quality-checks.sh --output-dir /private/tmp/memora-quality-final-1797372901` (`summary.json`) |
| Native polish / anti-slop / UI copy / responsive / generation audits | **Verified** host static: 0 blockers; copy 0 blockers/0 warnings; native polish 101 detector findings (26 warnings accepted, 75 existing exceptions); responsive 9 warnings accepted; generation 18/18 | commands in `docs/QUALITY_TESTING.md` / run logs |
| Design-refresh suite | **Verified** host: transcript 1/3/8/24 h parity, sidebar motion, existing interface/motion/loading/scroll checks | `bash tools/checks/run-design-refresh-checks.sh` |
| Optimization/performance host fixtures | **Verified** host: 0–50,000 HomeMinutes paged prefix parity, ranking parity through 1,000, storage/optimization checks | `tools/checks/run-optimization-checks.py` |
| Debug build | **Verified**: build succeeded, 1 existing AppIntents metadata warning | `bitrig build -destination generic/platform=iOS Simulator -configuration Debug` |
| Release build | **Verified**: build succeeded, 1 existing AppIntents metadata warning; Release binary contains no `IntelligenceMotionLab`/`Motion Lab`/DEBUG preview strings | `bitrig build -destination generic/platform=iOS Simulator -configuration Release`; `strings` check |
| Bitrig iOS preview | **Verified**: `Previewing iOS in Bitrig's simulator`, simulator build succeeded (1 existing AppIntents warning), exit 0 | `bitrig preview -platform iOS`; log `2026-12-16T07-29-42-dd95dadd` |
| Leak scan / quality runner tests | **Verified**: gitleaks no leaks (worktree 67 MB + 1,487 commits); `test_quality_runner.py` 9 tests passed | `bash tools/checks/run-leak-scan.sh`; `python3 -B tools/checks/test_quality_runner.py` |
| Touch E2E / XCUITest / accessibility audit / xctrace | **Resolved 2026-12-19** for simulator tooling: CoreSimulator now reports `1215.3` matching `simctl`; `simctl`/`xctrace` work and deterministic `tests/` E2E runs on a dedicated Xcode simulator. XCUITest target/accessibility audit remain Not Run and device checks remain Device Pending (`idb` absent, no XCTest target, no device permission). Historical 2026-12-16 blocker: wrapper expected 1215.3, installed 1174.21, `simctl list` timed out, `idb` absent, no XCTest target. | Rechecked 2026-12-19; see `docs/QUALITY_TESTING.md` |
| Physical-device build / preview | **Verified (build)**: per user approval Apple sign-in is OFF during development (`FeatureFlags.isAppleSignInEnabled = false`, `com.apple.developer.applesignin` removed from `Project.json`); `bitrig build -destination 'generic/platform=iOS' -configuration Debug` succeeded with 1 existing AppIntents warning. Actual device install/run and Apple sign-in authorization are **Not Run**; before release restore entitlement + flag together with a paid team | `bitrig build` log `2026-12-16T07-40-27-1924c081`; `docs/QUALITY_TESTING.md` |
| Auth toggle follow-up checks | **Verified**: design-refresh (13 auth presentation tests + all suites), native polish/anti-slop/UI copy/responsive/generation, live feature 4 compile configurations + 2 refusal runs, branch integration; Debug + Release simulator builds and simulator preview succeeded | `run-design-refresh-checks.sh`, `run-live-feature-checks.sh`, `run-native-polish-checks.sh`, `bitrig preview -platform iOS` (`2026-12-16T07-46-25-e8ac5aa1`) |
| Device / real service / VoiceOver / GPU / thermal / battery | **Not Run**: no physical device or paid API permission in this session | `docs/QUALITY_TESTING.md` |

### Host fixture numbers (not device claims)

- `CollectionPerformanceChecks`: `home-minutes-paged` median 0.020–0.024 ms at
  10k–50k records versus `home-minutes-full` 10.8–56.6 ms (host Apple Silicon
  fixture, 5 samples); 0–50,000 records and paged-prefix parity passed.
- `TranscriptActiveSegmentChecks`: 240/720/1,920/5,760 segments (1/3/8/24 h);
  exact parity with legacy lookup across sampled times and edge cases.
- `IntelligenceMotionChecks`: existing lifecycle/JSON/color/controller checks
  pass; GPU/device rendering was not measured.
- `optimization` output: collection persistence fixtures, local store
  statement reuse, recording recovery/resource lifecycle, search index and
  source lookup checks passed; these are host fixtures only.

## Record detail follow-up (user simulator feedback)

- **Ask AI questions before summary**: the summary field can hold a processing
  or failure notice, so non-empty text alone was not enough. `MeetingQuestionSuggestionsView`
  now mounts only for `meeting.status == .ready` with a non-empty summary; the
  failed/processing record in the built-in simulator showed no suggestion rows
  after the change.
- **Section tabs**: removed `pinnedViews: [.sectionHeaders]` and the `.bar`
  background from the record detail so 要約 / 文字起こし / ノート scroll away
  with the header/content instead of staying fixed.
- **Top translucency (final global fix)**: the earlier detail-only
  `protectsStatusBar` exception was superseded after simulator feedback that
  Home's status bar was still opaque while its navigation bar/buttons were
  translucent. `SidebarContainer` no longer paints an opaque status-bar strip
  on any screen; navigation bar system material continues through the status
  bar. Simulator pixels: old cover `#F8F8F8` (248,248,248); after removal the
  top strip and navigation bar both sample 253–254 material on Home (and
  252–253 on the record detail fixture). The Ask AI B Flow backdrop now shares
  the same unoccluded top edge without a special-case flag.
- **Transcript tab cleanup**: removed the 読みやすく表示 switch, transcript
  search button/field, and the redundant 文字起こし前 waiting title; rows show
  the readable projection by default (editing still opens the original text),
  and speaker labels use semibold subheadline (one step larger than caption).
  Deleted `TranscriptSearchControls.swift` and `TranscriptReadingOptions.swift`.
- **Record detail chrome**: removed trailing chevrons from participant and
  folder rows; each record toolbar action now has its own circular glass shape
  (play/share/AI edit via the custom `ToolbarActionItem` glass; the native
  menu via its system platter). Removed `.clipped()` from the floating capture
  host so the 52 pt plus glass rim is not cut at its edges.
- **Empty Ask AI suggestions**: the three rows reveal sequentially from the
  bottom candidate upward (fade + 10 pt rise, 95 ms steps, 280 ms ease-out) and
  appear immediately under Reduce Motion; removed the parent empty-state fade
  that competed with the stagger. Structural motion test added.
- **Checks**: detail presentation contract updated for all of the above;
  Debug/Release simulator builds, preview, design-refresh/native-polish/copy/
  responsive gates rerun. Device touch/VoiceOver validation remains Not Run;
  simulator interaction was inspected with `bitrig preview` and the built-in
  simulator.

## Decisions for accepted audit warnings

- `unvirtualized-list` warnings (26): bounded form/detail/dialog `ScrollView`s
  and horizontal table/action scrolls, not record archives; record lists use
  `List`/lazy stacks.
- `safe-area-off` warnings: B — Flow backdrop, tab quick menu, and DEBUG-only
  reference tabs are intentionally full-bleed or decorative hidden overlays.
- Responsive `scaleEffect` warnings (9): pressed-button feedback, lens/photo
  zoom, pull-to-new-chat, and interactive menu lean; none are layout fixes.
- UI copy `deslop-ja` 10 advisory findings did not produce copy-audit blocker
  or warning; no user-facing copy was changed in this pass.

## Remaining / boundaries

- Physical-device and live-service checks remain outstanding (recording,
  microphone/speech, Live Activity/widget, Omi/Bluetooth, HealthKit, StoreKit,
  sign-in, Gmail/Notion/Calendar/CloudKit, VoiceOver, real IME, real device
  Dynamic Type/Reduce Motion/Transparency/Contrast, GPU/thermal/battery/FPS).
- 2026-12-19 update: the local simulator runtime/tool mismatch was resolved
  without changing OS/Xcode/runtime/signing; deterministic touch E2E now runs on
  a dedicated Xcode simulator and Bitrig Simulator Use operates the built-in
  simulator. DEBUG hooks, programmatic renders and host fixtures are still not
  touch E2E or device validation.
- Apple sign-in is intentionally OFF during development while testing with a
  Personal Team: the entitlement is removed and the approved Auth row shows
  「準備中」 without requesting authorization. Before release, use a paid Apple
  Developer Program team, enable Sign In with Apple for the App ID, restore
  `com.apple.developer.applesignin` in `Project.json`, and set
  `FeatureFlags.isAppleSignInEnabled = true` together. Removing only the
  entitlement while leaving the flag on would still fail authorization.
- No paid AI/API calls were made; model-quality/latency comparisons remain
  unmeasured.
