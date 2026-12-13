# Memora — Figma fidelity and Intelligence P0 report

Date: 2026-12-13. Branch `feat/figma-fidelity`. Base `68d55d08`; the review
commit `79d389b7` is an ancestor and was not checked out or reset to.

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

## 1.1 Presentation follow-up (2026-12-13)

- Figma Dev Mode status is not exposed by the current MCP/Plugin API
  (`getDevStatusAsync` is absent); no Ready-for-dev list is claimed. See
  `UI_PRESENTATION_AUDIT.md`.
- The calendar connection sheet no longer uses `.fullScreenCover` plus a custom
  dim/card transition. It is a native `.sheet`; the sheet owns the dim, drag,
  snap and dismissal. The full-width native surface is 393 pt instead of the
  371 pt frame; that 11 pt inset is a recorded native-quality tradeoff.
- The recording sheet is native and allows swipe dismissal; the recording
  continues. `RecordingMeterPolicy` keeps the compact waveform input active
  while the sheet is visible and stops it in the notes editor/background.
- Motion evidence: `docs/figma-work/video/calendar-sheet-cycle.mov`,
  `recording-sheet-cycle.mov` and 50 ms frame strips.
- Shared `MemoraSheetConfiguration` / `.memoraSheet` holds the native detents,
  corner, indicator and surface for the two repaired sheets.
- Splash SSIM against the Figma frame is **0.9918**, meeting the 0.98 target;
  other whole-screen SSIM values are lower because backgrounds/sample states
  differ and are recorded in `UI_VISUAL_VALIDATION.md`.
- Dynamic Type: calendar sheet uses the large detent with scrolling, recording
  sheet uses the large detent, and sidebar labels wrap. The login button/terms
  text remains at its Figma size and is a recorded gap.

## 2. Figma node → SwiftUI

| Figma node | Screen | SwiftUI |
| --- | --- | --- |
| `57:1614` / `57:1642` | Splash Light / Dark | `MemoraSplashView`, `MemoraSplashTimeline`, `MemoraLaunchView` |
| `57:1589` | Login / Signup | `AuthView`, `AuthProviderButton` |
| `57:1682` | Sidebar | `FileSidebarView`, `SidebarHeaderView`, `SidebarAccountFooter` |
| `57:1810` | Home, calendar disconnected | `HomeView`, `UpcomingEventsRow`, `CalendarConnectCard`, `CalendarConnectionSheet` |
| `57:2025` | Calendar connection card | `CalendarConnectionSheet` |
| `57:2131` | Home, calendar connected | `HomeView`, `UpcomingEventsRow`, `HomeCalendarEventCard` |
| `61:2247` | Recording sheet | `CaptureSessionView`, `RecordingWaveform`, `RecordingTimerText` |

Assets: `LoginBackground`, `CalendarConnectionPhoto`, `CalendarGoogle` and the
Lucide info glyph. Temporary Figma MCP URLs are not used in app code.

## 3. Screenshots

- Figma references: `docs/figma-work/figma/`.
- Before: `docs/figma-work/before/home.png`.
- After: `docs/figma-work/after/*-393.png` for light and dark Home, sidebar,
  login, calendar card, recording and splash frames.
- Side-by-side: `docs/figma-work/after/compare-*.png`.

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
- Calendar card matches the 371 × 505 frame; the photo, buttons and title are
  within a few points. The overlay is a custom card so the width is exact.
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
- Real microphone waveform, real permission prompts, real calendar events and
  a real device/VoiceOver/IME run.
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
  `RecordingMeterPolicyChecks` and `SplashTimelineChecks`.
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
- Real EventKit permission prompts and a real calendar account need a device.

## 11. Device checks

- EventKit re-sync, two calendars, permission denial, Bluetooth interruption,
  long recording, real waveform, VoiceOver, Japanese IME and large Dynamic Type
  need a device or interactive run.

## 12. Commits

- `7b9e3738` — Work_v2 screens and knowledge state separation.
- `68d55d08` — base handoff (contains `79d389b7` and the intelligence work).
- `17bd7dc9` — native calendar/recording sheets, live meter policy, splash
  offset and motion evidence.
- `4fff5c0e` — Dynamic Type for the calendar sheet and sidebar, accessibility
  captures, SSIM measurements.
- Earlier intelligence commits: `767825fa`, `c2cc1b29`, `1eb5061f`,
  `8a920321`, `75d160f7`, `cb26a318`.

## 13. HEAD

- Code delivery HEAD: `4fff5c0e`.
- The report commit follows it; `git log --oneline -1` is the latest.

## 14. Rollback

- Recovery tags: `backup/pre-figma-fidelity` at `68d55d08` and
  `backup/pre-native-sheet` at `fb3ca455`.
- Revert the UI commit to restore the previous screens; the app data store,
  Keychain, recordings and existing records are not migrated or deleted by this
  work.
- For a full reset of this branch: `git reset --hard backup/pre-figma-fidelity`
  (only on the work branch; never on the user's branch).
