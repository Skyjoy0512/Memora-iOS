# Memora — presentation audit and motion validation

Date: 2026-12-13. Branch `fix/native-sheet-fidelity`, base `fb3ca455`.

## 1. Figma Dev Mode status

The file key is `EoiMnxa7Htd1wSWobEjYCP`, page `Work_v2` (`57:1529`). The current
Figma MCP can read metadata, design context, screenshots, motion context,
components and variables, but it does not expose a node's Dev Mode status:

- `get_metadata` returns no `devStatus` attribute.
- A read-only `use_figma` probe found no `getDevStatusAsync` or `devStatus`
  property on a `FRAME`; the API throws `no such property`.
- No REST token is configured for a direct `/v1/files/:key/nodes` request; an
  unauthenticated request returns 403.
- The document lists an `Archive` page (`41:35`); no frame from it was adopted.

**Therefore no Ready-for-dev list is claimed.** The eight Work_v2 nodes in the
prior approved instruction remain the working set; no unapproved or archived
screen was adopted as an official specification. The page contains no
cancellation-confirmation frame; the existing native `.confirmationDialog` is
retained.

## 2. Root cause of the two-stage sheet

`HomeView` presented `CalendarConnectionSheet` with `.fullScreenCover`. That
view then drew its own full-screen material/black dim inside a `ZStack` and gave
the 371 pt card a `.transition(.move(edge: .bottom))`. The full-screen cover and
the inner card were two presentations, so a gray surface appeared first and the
card followed.

## 3. Fix

- The calendar card is now a normal `.sheet`.
- The sheet owns the dim, drag, snap, background interaction and dismissal.
- The card content is the sheet surface; there is no custom dim, no
  `fullScreenCover`, no `move(edge: .bottom)` and no second animation.
- The sheet is 505 pt high with corner radius 16 and no drag indicator. It is
  full width; the frame is 371 pt with 11 pt side insets. The inset-card version
  was tried and rejected: with a native sheet it created a second visible
  surface. Native presentation quality wins; the 11 pt difference is recorded.
- The shared `MemoraSheetConfiguration` and `.memoraSheet(_:)` modifier now
  hold the detents, corner radius, drag indicator and surface. The calendar and
  recording sheets use it; other native sheets can adopt it incrementally.
- The recording sheet remains a native `.sheet` with `presentationDetents`,
  `presentationCornerRadius(33)`, `presentationBackground`, hidden drag
  indicator and a custom in-surface grabber. No full-screen layer or manual
  transition is used.
- `canShowInputMeter` no longer excludes the compact recording card. The
  `RecordingMeterPolicy` check verifies that the compact card is active while
  the notes editor and background are not. Closing the sheet stops the meter
  without stopping recording; swiping the sheet down is now allowed and the
  recording continues, with the active recording strip as the re-entry point.

## 4. Presentation inventory

| Surface | Presentation | Verdict |
| --- | --- | --- |
| Calendar connection card | Native `.sheet`, 505 pt, clear custom dim removed | Fixed |
| Recording sheet | Native `.sheet`, 400 pt / large, 33 corner | Native; compact meter fixed |
| Recording method | Native `.sheet`, medium / large | Native |
| Rename, folder picker, selection, creation, task, source sheets | Native `.sheet` with detents | Native |
| Auth | `.fullScreenCover` | Correct: full-screen account surface |
| Camera | `.fullScreenCover` | Correct: camera surface |
| Active call | `.fullScreenCover` | Correct: call surface |
| Marketplace detail | `.fullScreenCover` | Correct: detail surface |
| Photo viewer | `.fullScreenCover` | Correct: full-screen image |
| In-content AI cards/popovers | `overlay` / transitions | Not bottom sheets |
| Sidebar, tab bar, FAB | Custom navigation / glass morphing | Not sheets |

No other normal bottom sheet uses a full-screen background or a second
presentation. The final recording sheet also allows native swipe dismissal; the
recording continues and the active-recording strip is the re-entry point.

`MemoraSheetConfiguration` / `.memoraSheet(_:)` now centralises detents, corner
radius, drag indicator and surface. The calendar and recording sheets use it;
other native sheets can adopt it without changing their behavior.

## 5. Motion evidence

`docs/figma-work/video/`:

- `calendar-sheet-cycle.mov`
- `calendar-sheet-open-frames.png` (5.30–6.45 s, 50 ms apart)
- `calendar-sheet-close-frames.png` (8.40–9.35 s, 50 ms apart)
- `recording-sheet-cycle.mov`
- `recording-sheet-cycle-frames.png`
- `README.md`

Observed: the background is stationary and dims in place, while only the sheet
surface rises or falls. No gray layer slides separately, no flash, and no
replaced background. The recording waveform frames use a synthetic level
fixture; the production meter is enabled, but a real microphone run remains a
device check.

## 6. Static evidence and tests

- `docs/figma-work/after/calendar-sheet-native-393.png`
- `docs/figma-work/after/recording-393.png`
- `docs/figma-work/after/recording-live-waveform-393.png`
- `docs/figma-work/after/overlay-calendar-sheet-native.png` and
  `difference-calendar-sheet-native.png`
- `docs/figma-work/after/overlay-recording-native.png` and
  `difference-recording-native.png`
- `RecordingMeterPolicyChecks` and `SplashTimelineChecks`: **passed**.
- `run-next-generation-checks.sh`: **exit 0**, 151 passed lines on the final
  build.
- Standard SSIM was measured with `skimage`; splash **0.9918** meets 0.98.
  Other full-frame values are 0.46–0.84 because the reference backgrounds and
  sample states differ (see the table in `UI_VISUAL_VALIDATION.md`). No 0.98
  claim is made for those screens.

## 7. Remaining checks

- Real microphone waveform, real iOS permission prompts, VoiceOver, Japanese
  IME, and a real device run. The synthetic-level frames prove the waveform
  renderer, not microphone capture.
- Dynamic Type: calendar sheet (large detent + scroll), recording sheet (large
  detent/details) and sidebar (two-line labels) adapt; the login screen's
  buttons/terms remain fixed and are a recorded gap.
- `RecordingMeterPolicyChecks` passed; the full suite is recorded in the final
  report.
- The Figma Ready-for-dev status cannot be read with the current MCP; do not
  claim it.
- The full-width calendar sheet differs from the 371 pt frame by 11 pt per
  side; it is a deliberate native-presentation tradeoff.
