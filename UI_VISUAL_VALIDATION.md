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
| Calendar sheet | `calendar-sheet-native-393.png` | `calendar-sheet-dark-393.png` | Native sheet 393 × 505; photo 239; buttons 331 × 47, gap 5 | The full-screen overlay and the custom dim are removed. The native sheet owns the dim, drag and dismissal; the photo/content is the sheet surface. The frame is 371 wide with 11 pt side insets; that inset is the documented native-presentation difference. Card top 347 vs 341. Google Calendar explains that the service is absent. |
| Home connected | `home-connected-393.png` | `home-connected-dark-393.png` | Card 361 × 60; title 16 semibold; time 12 | Real `UpcomingMeeting` drives the date/title/time. The Figma sample event is not stored. The connected-empty state is `home-connected-empty-393.png`. |
| Recording | `recording-393.png`, `recording-live-waveform-393.png` | `recording-dark-393.png` | Card 400 high; title 16; timer 32; controls 167 × 40 | Native sheet, full width. Title, timer, baseline and controls align within about 10 pt; the side/bottom difference is the native sheet boundary. The waveform is drawn from the real level meter; the captured bars use a synthetic fixture because this run has no microphone input. The compact sheet keeps the meter active. |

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

## Measurements (393 × 852, logical points)

| Screen | Element | Frame | Implementation | Difference |
| --- | --- | --- | --- | --- |
| Splash | Symbol | 146 × 54, centre 27 above centre | 146 × 54.6 at 27 above | 0 / ≤ 0.6 |
| Login | Symbol / wordmark | 136 × 51 / 97 wide | 136 / 97 | 0 |
| Login | Provider buttons | 361 × 52, gap 11, side 16 | 361 × 52, gap 11, side 16 | 0 |
| Login | Bottom block | buttons top 672 | about 680 | about 8 low |
| Sidebar | Open width | 293 incl. 17 pt leading gap | 293 | 0 |
| Sidebar | Nav row pitch | 46 | 46 | 0 |
| Sidebar | Footer | 67 high; profile 48; new chat 142 × 48 | same | 0 |
| Home | Calendar card | 361 × 60, side 16; tile 42; button 95 × 33 | same | 0 on the card |
| Home | Section heading | 123 top | about 140 | about 17 low (native List inset) |
| Calendar sheet | Sheet width | 371 (11 pt insets) | 393 full width | 22 wider; documented native tradeoff |
| Calendar sheet | Sheet height / photo | 505 / 239 | 505 / 239 | 0 height |
| Calendar sheet | Provider buttons | 331 × 47, gap 5 | 331 × 47, gap 5 | 0 |
| Calendar sheet | Sheet top | 341 | 347 | 6 low |
| Recording | Sheet width / height | 376 / 400 | 393 / 400 | 17 wider; native boundary |
| Recording | Title / timer | 16 / 32 | 16 / 32 | 0 |
| Recording | Controls | 167 × 40 | 167 × 40 | 0 |
| Recording | Sheet top | 444 | about 454 | about 10 low |

Comparison files: `docs/figma-work/after/compare-*.png`; native overlays and
difference images: `overlay-calendar-sheet-native.png`,
`difference-calendar-sheet-native.png`, `overlay-recording-native.png`,
`difference-recording-native.png`.

**SSIM:** measured with `skimage.metrics.structural_similarity` (RGB, full
393 × 852 frame, data range 255):

| Screen | SSIM | Notes |
| --- | --- | --- |
| Splash | **0.9918** | Meets the 0.98 target; symbol crop alone 0.9636 because of antialiasing |
| Home disconnected | 0.8320 | Reference is a blank screenshot with a sample date; implementation keeps the real empty state |
| Home connected | 0.8392 | Reference uses a sample event; implementation uses a fixture event |
| Sidebar | 0.7229 | Reference has 15 sample chat titles; implementation has real/empty sections |
| Login | 0.4618 | Background photo crop, added local/close controls and blur |
| Calendar sheet | 0.6266 | Native sheet is full width vs the 371 pt frame; content/background differ |
| Recording | 0.7750 | Native sheet is full width vs 376 pt; waveform/background differ |

Only the splash is a static, like-for-like region and meets 0.98. The other
values are retained as evidence of the documented differences, not as a pass
claim. The position table and motion evidence are the measured results.

## Dynamic Type

- `sidebar-a11y-393.png`: navigation labels wrap to two lines; the recent/chat
  list scrolls; the footer remains fixed.
- `calendar-sheet-a11y-393.png`: the native sheet uses the `.large` detent, the
  photo reduces to 180 pt, the text scales and the content scrolls.
- `recording-a11y-393.png`: the native sheet uses the `.large` detent and the
  details editor; the title, timer and controls remain reachable.
- `login-a11y-393.png`: the photo and brand remain, but the login button/terms
  text is still fixed at its Figma size. Full Dynamic Type on the login screen
  is **not** claimed; it is a recorded gap.

## Motion validation

## Dynamic Type

- `sidebar-a11y-393.png`: navigation labels wrap to two lines; the recent/chat
  list scrolls; the footer remains fixed.
- `calendar-sheet-a11y-393.png`: the native sheet uses the `.large` detent, the
  photo reduces to 180 pt, the text scales and the content scrolls.
- `recording-a11y-393.png`: the native sheet uses the `.large` detent and the
  details editor; the title, timer and controls remain reachable.
- `login-a11y-393.png`: the photo and brand remain, but the login button/terms
  text is still fixed at its Figma size. Full Dynamic Type on the login screen
  is **not** claimed; it is a recorded gap.

## Motion validation

The sheet motion is checked from simulator recordings, not stills:
`docs/figma-work/video/calendar-sheet-cycle.mov` and
`recording-sheet-cycle.mov`, with 50 ms frame strips. The calendar card rises
and falls as one native sheet surface while the background stays fixed and
dims in place; the previously reported gray layer rising before the sheet is
gone. The recording sheet uses the same native present/dismiss path.

## Known limits

## Known limits

- Apple/Google sign-in have no backend; the visual labels are shown with an
  explanation, not a completed authentication.
- Google Calendar has no OAuth/API implementation; its state is explicit.
- EventKit needs a real calendar to show the connected card with a real event.
- Figma Ready-for-dev status is not exposed by the current MCP/Plugin API; no
  Ready list is claimed.
- The calendar sheet is full width rather than 371 pt; the recording sheet is
  full width rather than 376 pt. Both are native-presentation tradeoffs.
- Real microphone waveform, real permission prompts, VoiceOver and Japanese IME
  need a device.
