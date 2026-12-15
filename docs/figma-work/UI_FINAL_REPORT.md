# Memora — Figma fidelity and Intelligence P0 report

Date: 2026-12-13. Branch `fix/native-sheet-fidelity`. Base `fb3ca455`;
recovery tags `backup/pre-figma-fidelity` and `backup/pre-native-sheet`.

## 1. Change summary

- Rebuilt the Splash, Login, Sidebar, Home calendar states, calendar connection
  card and recording sheet against the Work_v2 Figma frames.
- Added the approved 2-second splash timeline with a native canvas renderer,
  Reduce Motion fallback and an OS launch screen that uses the same mark.
- Kept the personal workspace local-first. Apple/Google sign-in and Google
  Calendar are presented honestly: they explain that the service is not
  connected rather than creating a fake account or event.
- Separated business knowledge states in projections, briefs, answers and
  generated documents, guarded stale proposal confirmation, and retained
  cross-meeting evidence so privacy cannot be relaxed by dropping a citation.
- Established and documented the repeatable Figma MCP → SwiftUI fidelity flow in
  `docs/FIGMA_FIDELITY_WORKFLOW.md`; the Calendar / Connect `84:53` pilot is the
  first screen implemented under it.

## 1.1 Presentation follow-up (2026-12-13)

- Figma Dev Mode status **is** readable as `node.devStatus.type` in a read-only
  `use_figma` call. `figma.getDevStatusAsync()` does not exist, and
  `get_metadata` does not expose the status (and can omit children). The
  earlier report under-reported this; the corrected method and workflow are in
  `docs/FIGMA_FIDELITY_WORKFLOW.md` and `UI_PRESENTATION_AUDIT.md`.
- The calendar connection sheet no longer uses `.fullScreenCover` plus a custom
  dim/card transition. It is a native `.sheet`; the sheet owns the dim, drag,
  snap and dismissal. On iOS 26+ the fixed-detent sheet is an inset card
  (377 × 523 at 8 pt insets) and the system scales its content by 377/393.
  The content multiplies design points by 393/377 and ignores the bottom safe
  area for the compact card, so the rendered content matches the 371 × 523
  frame. The 6 pt wider card and 3 pt screen inset are recorded native
  differences.
- The recording sheet is native and allows swipe dismissal; the recording
  continues. `RecordingMeterPolicy` keeps the compact waveform input active
  while the sheet is visible and stops it in the notes editor/background.
- Motion evidence: `docs/figma-work/video/calendar-connect-84-53-cycle.mov`
  (real home tap, swipe close, reopen and button close), the recording sheet
  cycle, and 50 ms frame strips.
- Shared `MemoraSheetConfiguration` / `.memoraSheet` holds the native detents,
  corner, indicator and surface for the two repaired sheets.
- Splash SSIM against the Figma frame is **0.9918**, meeting the 0.98 target;
  other whole-screen SSIM values are lower because backgrounds/sample states
  differ and are recorded in `UI_VISUAL_VALIDATION.md`.
- Dynamic Type: the calendar sheet uses `.large` at accessibility sizes with
  the design points (no scale compensation); recording uses the large detent;
  sidebar labels wrap. The login button/terms text remains at its Figma size
  and is a recorded gap.

## 1.2 Figma MCP fidelity pilot — Calendar / Connect `84:53`

- `READY_FOR_DEV` was read from `node.devStatus` (47 descendants, 393 × 852).
- The screen is implemented from the latest Figma: ambient-gradient hero,
  Apple/Memora/Google badges and rail, `予定を、記録へ。`, the two provider rows
  and `あとで設定する`. The old `57:2025` photo card is no longer referenced.
- Assets: `CalendarAmbientGradient`, `CalendarApple`, `CalendarGoogle`,
  `MemoraSymbol`. The full-frame Figma home screenshot is not shipped; the real
  Home is the background.
- The sheet was opened by tapping the real Home `連携する` control, not during
  the splash. The real EventKit prompt was captured, and both allow and deny
  paths were exercised. Google Calendar explains that it is not connected.
- Measured against the frame: sheet top 321 = 321; hero bottom 525 vs 526;
  title left 36 = 36 (top 553 vs 554); row lines 648/703/712/767 exactly. The
  323 pt content column is exact. The card is 377 vs 371 (native inset sheet).
- SSIM: full 0.8634, sheet 0.9076, hero **0.9883** (≥ 0.98), content 0.8603
  (SF Pro vs Inter glyph widths).
- The Figma mark's two-second loop is not played; the settled static mark is
  used so a settings sheet does not read as processing.
- Motion: `calendar-connect-84-53-cycle.mov` and four 50 ms strips; the
  background is fixed/dims in place and only the native sheet surface moves.

## 1.3 Ready-for-dev batch

The remaining Ready-for-dev frames were audited in the latest Figma. Legal
Terms/Privacy, the recording cancel confirmation, the Omi device flow,
troubleshooting/details and the FAB add sheet are implemented. The generic
Bluetooth details (`78:29`) is Blocked because this build has no generic BLE
audio path; the card explains that instead of faking a device. Per-screen
status, measurements, SSIM and blockers are in
`UI_READY_BATCH_REPORT.md` (kept in Git history from the original audit).

## 2. Figma node → SwiftUI

| Figma node | Screen | SwiftUI |
| --- | --- | --- |
| `57:1614` / `57:1642` | Splash Light / Dark | `MemoraSplashView`, `MemoraSplashTimeline`, `MemoraLaunchView` |
| `57:1589` | Login / Signup | `AuthView`, `AuthProviderButton` |
| `57:1682` | Sidebar | `FileSidebarView`, `SidebarHeaderView`, `SidebarAccountFooter` |
| `57:1810` | Home, calendar disconnected | `HomeView`, `UpcomingEventsRow`, `CalendarConnectCard`, `CalendarConnectionSheet` |
| `84:53` | Calendar / Connect — B Editorial (READY_FOR_DEV) | `CalendarConnectionSheet` |
| `57:2131` | Home, calendar connected | `HomeView`, `UpcomingEventsRow`, `HomeCalendarEventCard` |
| `61:2247` | Recording sheet | `CaptureSessionView`, `RecordingWaveform`, `RecordingTimerText` |

Assets: `LoginBackground`, `CalendarAmbientGradient`, `CalendarApple`,
`CalendarGoogle` and `MemoraSymbol`. Temporary Figma MCP URLs are not used in
app code; the unused `CalendarConnectionPhoto` set was removed.

## 3. Screenshots

- Figma references: `docs/figma-work/figma/`.
- Before: `docs/figma-work/before/home.png`.
- After: `docs/figma-work/after/*-393.png` for light and dark Home, sidebar,
  login, calendar card, recording and splash frames.
- Side-by-side: `docs/figma-work/after/compare-*.png`.
- Calendar pilot: `docs/figma-work/figma/calendar-connect-84-53.png`,
  `docs/figma-work/after/calendar-connect-84-53.png`, its compare/overlay/
  difference files, the permission/Google states, the a11y capture and
  `docs/figma-work/video/calendar-84-53-*-frames.png`.

## 4. Differences and reasons

- Splash motion matches the supplied tracks; the OS launch screen is static and
  its simulator snapshot cache was not refreshed, so only the SwiftUI splash is
  visually verified.
- Login adds a close control and a small "このiPhoneで続ける" chip because the
  Figma frame has no dismissal and the local-first path must remain reachable.
  Buttons are about 8–12 pt below the frame at the bottom.
- Sidebar uses 293 pt open width, matching the main-surface start. A search icon
  and a compact Tasks/Documents/People group keep existing routes reachable;
  the frame has neither. Recent/chat sections are empty until real data exists.
- Home's section heading is about 17 pt below the frame because a native plain
  List adds its top content inset. A negative offset clipped under the
  navigation bar and was rejected.
- Calendar card (`84:53`) matches the 371 × 523 frame's content: sheet top,
  title position, row lines and 323 pt column are exact. The native card is
  377 wide at 8 pt insets (frame 371 at 11 pt); the system's 377/393 content
  scale is compensated. The title font is SF Pro, so its Japanese run is
  narrower than Inter (157 vs 175 pt).
- Recording uses the native sheet: 393 wide and bottom-safe-area bound versus
  the frame's 376 wide with 9 pt side margins and an 8 pt bottom gap. Title,
  timer, dotted baseline and controls align within about 10 pt. An inset-card
  variant was tried and rejected because the native sheet left a visible rim.
- System SF Pro replaces the Figma Inter/Noto families. The approved outlined
  wordmark is used; the mark geometry is the existing 428:160 asset.

## 5. Implemented

- Splash light/dark, timeline, Reduce Motion, static launch symbol.
- Optional account screen with honest unavailable-service states, real terms
  labels that explain they are not published, and local continuation.
- Sidebar order, real recent records and chat history, profile/new-chat footer,
  preserved search, Tasks, Documents, People and Settings access.
- Home disconnected card, first-connection card, iOS EventKit permission flow,
  connected event card and distinct connected-empty state.
- Recording card with title, timer, live waveform, pause/complete, close, and
  the existing details/markers/power options in the large detent.
- Knowledge semantic predicates, projection/brief/context/living-document
  separation, stale proposal withdrawal, cross-meeting evidence retention.

## 6. Not implemented / blocked

- Apple and Google sign-in services; no fake account is created.
- Public terms/privacy pages; no placeholder URL is written.
- Google Calendar OAuth/API and duplicate-event merging; the button explains
  this. iOS/EventKit is the only live connection path.
- Real microphone waveform and a real device/VoiceOver/IME run. The calendar
  prompt, allow and deny paths were exercised in the simulator.
- Level 2 model extraction remains behind its flag; no real model call.
- Scheduled weekly intelligence and Live Context remain outside this scope.

## 7. Builds

| Configuration | Result |
| --- | --- |
| Debug, iOS Simulator | **Passed** |
| Release, iOS Simulator | **Passed** |
| Device | Not run |

## 8. Tests

- `run-next-generation-checks.sh`: **exit 0** (151 lines containing “passed”;
  the script is the source of truth). It includes
  `RecordingMeterPolicyChecks` and `SplashTimelineChecks` and was rerun after
  the final 84:53 code/assets.
- `run-splash-timeline-checks.sh`: **passed**.
- `run-knowledge-core-checks.sh`: **exit 0**; core, context, pack, diff, living
  document, scale, audio citation, source, revision, evidence, Level 2 and
  write-queue checks passed.
- Design refresh: `DesignTokenChecks`, `SettingsPresentationChecks` and
  `LucideIconChecks` passed. `ExperiencePresentationChecks` still asserts the
  removed Projects tab (`case projects`, `ProjectsRootView`); those expectations
  predate this branch. The scoped search label is present; no test was deleted,
  disabled or edited.
- `run-project-search-quality.py`: passed in the suite; hybrid search metrics
  remain hit@1 23/23, MRR 1.000.
- Figma pilot `84:53`: `READY_FOR_DEV` read; positions 0–1 pt (sheet top,
  hero bottom, title left/top, row lines); SSIM full 0.8634 / hero **0.9883**;
  real EventKit prompt, allow and deny paths exercised; Google unavailable
  alert captured; genuine Home tap and native open/swipe-close/reopen motion
  recorded.

## 9. Performance

- Knowledge selection at 10,000 items, host: context 72.59 ms, projection
  6.08 ms, diff 37.98 ms (`KnowledgeScaleChecks`, latest suite).
- Model-ready launch timing on the final build (empty store): 3.44–8.25 ms
  across eight samples, from `memoraPerformanceLog`.
- Total cold launch, scroll, memory and real-device extraction: **Not
  Measured**. The launch-screen wall time is dominated by simulator first-frame
  setup and is not app work.

## 10. External blockers

- Apple/Google auth credentials and a Google Calendar OAuth client are not
  configured. `MemoraGoogleClientID` is empty.
- No public terms/privacy URL is configured.
- A real calendar account and a physical-device EventKit sync need a device; the
  permission prompt, allow and deny paths were exercised in the simulator.

## 11. Device checks

- EventKit re-sync with two calendars, Bluetooth interruption, long recording,
  real waveform, VoiceOver and Japanese IME need a device. Permission denial was
  exercised in the simulator; large Dynamic Type was captured, with the Home
  screen's pre-existing large-text overlap noted.

## 12. Commits

- `7b9e3738` — Work_v2 screens and knowledge state separation.
- `68d55d08` — base handoff (contains `79d389b7` and the intelligence work).
- `17bd7dc9` — native calendar/recording sheets, live meter policy, splash
  offset and motion evidence.
- `4fff5c0e` — Dynamic Type for the calendar sheet and sidebar, accessibility
  captures, SSIM measurements.
- `6dfe7a12` — READY_FOR_DEV calendar connect screen, native inset-sheet
  geometry, real assets, permission states and motion evidence.
- `73d70c00` — Ready-for-dev legal, device, cancel and add-sheet screens.
- Earlier intelligence commits: `767825fa`, `c2cc1b29`, `1eb5061f`,
  `8a920321`, `75d160f7`, `cb26a318`.

## 13. HEAD

- Code delivery HEAD: `73d70c00`.
- The batch report/docs commit follows it; `git log --oneline -1` is the latest.

## 14. Rollback

- Recovery tags: `backup/pre-figma-fidelity` at `68d55d08`,
  `backup/pre-native-sheet` at `fb3ca455`, and
  `backup/pre-calendar-84-53` at `bb79a353` (before this pilot).
- Revert the UI commit to restore the previous screens; the app data store,
  Keychain, recordings and existing records are not migrated or deleted by this
  work.
- For a full reset of this branch: `git reset --hard backup/pre-figma-fidelity`
  (only on the work branch; never on the user's branch).
