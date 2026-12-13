# Memora UI — visual validation

## Method

- Figma screenshots: `docs/figma-work/figma/` (`splash-light`, `splash-dark`,
  `login`, `sidebar`, `home-disconnected`, `calendar-sheet`, `home-connected`,
  `recording`), captured from the Work_v2 nodes.
- Before screenshots: `docs/figma-work/before/`.
- After screenshots: `docs/figma-work/after/`.
- Reference device: iPhone 18 Pro Max simulator (393 pt logical width).
- Light and dark appearances; Reduce Motion checked for the splash.
- Static placement target: within 2 pt where the system does not own the
  rendering. Font rasterisation, photo crop and Liquid Glass are compared
  visually and the difference is written down, not scored as pixel identity.

## Baseline

`docs/figma-work/before/home.png` — Home at `68d55d08` with sample minutes.
The current screen was captured before the UI edits. Sidebar, login and the
recording sheet were not reachable through a stable automation surface in this
environment; their baseline is the source at `68d55d08` plus the Figma
reference, and the after captures are taken through the app.

## Results (393 × 852 simulator, iPhone 15 Pro class)

| Screen | Light | Dark | Diff | Notes |
| --- | --- | --- | --- | --- |
| Splash | `splash-light-0.0/0.3/0.7/1.0/1.5-393.png` | `splash-dark-1.5-393.png` | Symbol 146 × 54.6 pt, centre 27 pt above centre | Timeline stills rendered at fixed times; see the exact curve checks. The static OS launch screen is system-owned and its cached snapshot was not refreshed by reinstall, so only the SwiftUI splash is visually verified. |
| Login | `login-393.png` | Not captured | Buttons 361 × 52, gap 11, side 16; symbol 136; wordmark 97 | Bottom block sits about 8–12 pt lower than the frame. The top-left local-continue chip and top-right close are intentional additions; the Figma frame has no dismissal, but local use must stay reachable. Apple/Google have no service, so they explain instead of signing in. The terms are not fake links. |
| Sidebar | `sidebar-393.png` | `sidebar-dark-393.png` | Width 293; wordmark 97 at about 66 pt; nav rows 46; footer 67 | The main surface begins at 293 pt, matching the frame. The search icon and compact Tasks/Documents/People group are additions that keep existing routes reachable. Recent/chat sections are empty because sample records are filtered out; production reads real project chats and AI history. Nav rows use `MemoraInterfaceIcon` (20 pt glyph in a 28 pt slot), so the text starts about 8 pt right of the frame. |
| Home disconnected | `home-disconnected-393.png` | Not captured | Card 361 × 60 at 16 pt margins; tile 42; button 95 × 33 | The section heading is about 17 pt lower than the frame because a native plain List adds its top content inset; a negative offset clipped under the navigation bar, so it was rejected. The existing minutes empty state is kept. |
| Calendar sheet | `calendar-sheet-393.png` | `calendar-sheet-dark-393.png` | Card 371 × 505 at bottom 6; photo 371 × 239; buttons 331 × 47, gap 5 | Card top 340 vs 341. The overlay is a custom bottom card so the exact width and photo header are possible. Google Calendar explains that the service is absent. |
| Home connected | `home-connected-393.png` | `home-connected-dark-393.png` | Card 361 × 60; title 16 semibold; time 12 | Real `UpcomingMeeting` drives the date/title/time. The Figma sample event is not stored. The connected-empty state is `home-connected-empty-393.png`. |
| Recording | `recording-393.png` | `recording-dark-393.png` | Card 400 high; title 16; timer 32; controls 167 × 40 | The native sheet is 393 wide with its own bottom safe area, while the frame is 376 wide with 9 pt side margins and an 8 pt bottom gap. Title, timer, dotted baseline and controls align within about 10 pt; the side/bottom difference is the native sheet boundary. An inset-card variant was tried and rejected because the native sheet left a visible outer rim. The waveform is live input, not the Figma bitmap. |

## Side-by-side files

`docs/figma-work/after/compare-<screen>.png` contains the Figma frame and the
implementation at the same height. The comparison is a visual aid, not a pixel
score.

## Checks

```sh
bash tools/checks/run-splash-timeline-checks.sh
bash tools/checks/run-knowledge-core-checks.sh
bash tools/checks/run-design-refresh-checks.sh
```

- `SplashTimelineChecks`: **passed** (all segment boundaries, monotonic values, curve bounds).
- `KnowledgeCoreChecks`, `KnowledgeContextChecks`, `LivingDocumentChecks`: **passed** after the P0 separation changes.
- Design refresh: DesignTokenChecks, SettingsPresentationChecks and LucideIconChecks **passed**; ExperiencePresentationChecks still asserts the removed Projects tab (`case projects`, `ProjectsRootView`) and the old full-width sidebar search row. The Projects expectations predate this branch, and the search row was replaced by the approved icon. No test was edited, disabled or deleted; the module is recorded as a stale pre-IA contract.

## Known limits

- Apple/Google sign-in have no backend; the visual labels are shown with an
  explanation, not a completed authentication.
- Google Calendar has no OAuth/API implementation; its state is explicit.
- EventKit needs a real calendar to show the connected card with a real event.
