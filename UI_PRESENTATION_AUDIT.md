# Memora — presentation audit and motion validation

Date: 2026-12-13. Branch `fix/native-sheet-fidelity`, base `fb3ca455`.
Pilot: Calendar / Connect — B Editorial, node `84:53` (`READY_FOR_DEV`).

## 1. Figma access and Dev Mode status

Environment: OpenCode 2.4.2, model DeepSeek V4.1 Flash 1017
(`opencode-go/deepseek-v4.1-flash`), no model switching. The Figma MCP exposed
56 tools; the 393 × 852 screenshot was visible in-session; `whoami` confirmed a
Full seat with specs and code layers enabled. The MCP is supplied through the
Bitrig OpenCode shim, not `~/.config/opencode/opencode.jsonc`. No OAuth token or
account detail is stored in the repository.

The file key is `EoiMnxa7Htd1wSWobEjYCP`, page `Work_v2` (`57:1529`).

Dev Status **is** readable through the read-only Plugin API:

```js
const node = await figma.getNodeByIdAsync("84:53");
node.devStatus // { type: "READY_FOR_DEV" }
```

`figma.getDevStatusAsync()` does not exist, and `get_metadata` does not return
the status. The earlier probe looked for the async method and therefore
under-reported this capability; the corrected method is `node.devStatus`.
`get_metadata` also returned only the frame for `84:53` (no children), which is
the known sparse-response failure. `get_design_context` and `use_figma` returned
the 47 descendants.

Verified for `84:53`: 393 × 852 frame, 47 descendants, 371 × 523 sheet at
`(11, 321)` with radius 30, 204 pt hero, 62/76/62 pt badge circles, 323 pt
content column, two 56 pt rows at radius 16, and a 40 pt "あとで設定する"
row. Variables read: `symbol/black` `#000000` and `Labels/Secondary`
`#3c3c4399`. The design context reported a two-second mark timeline on
`84:97`–`84:99`; interaction context reported `0/0`.

Only `READY_FOR_DEV` is treated as a specification. No Archive frame and no
unapproved screen was adopted.

## 2. Root cause of the two-stage sheet

`HomeView` presented `CalendarConnectionSheet` with `.fullScreenCover`. That
view then drew its own full-screen material/black dim inside a `ZStack` and gave
the card a `.transition(.move(edge: .bottom))`. The full-screen cover and the
inner card were two presentations, so a gray surface appeared first and the
card followed.

## 3. Current implementation

- The calendar screen is one native `.sheet`. The sheet owns the dim, drag,
  snap, background interaction and dismissal.
- No custom dim, no `fullScreenCover`, no `move(edge: .bottom)` and no second
  surface animation.
- `.memoraSheet` applies a 511 pt detent, corner radius 30, hidden drag
  indicator and the card surface. The detent switches to `.large` at
  accessibility text sizes.
- On iOS 26+ the non-`.large` sheet is a 377 pt inset card with 8 pt screen
  insets, and the system scales its content by `377 / 393`. Design points are
  multiplied by `393 / 377`; the card renders 371 × 523 and the content column
  renders 323 pt. The bottom safe area is ignored for the compact card so the
  18 pt footer padding is preserved. This compensation is not applied at
  `.large`, where the sheet is full width.
- The hero uses the exported ambient-gradient image, the Apple and Google
  calendar assets, the shared `MemoraSymbol`, and a 186 pt rail. Positions are
  the Figma values.
- `Appleカレンダー` calls the real `CalendarService.requestAccess()`; a denial
  shows a native alert with `設定を開く`. `Googleカレンダー` explains that the
  service is not connected. No fake success state is created.
- `あとで設定する` dismisses the sheet. Swiping the sheet down is the native
  dismissal path.

## 4. Presentation inventory

| Surface | Presentation | Verdict |
| --- | --- | --- |
| Calendar connection card | Native `.sheet`, 511 pt compact / `.large`, 30 corner | Fixed |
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

`MemoraSheetConfiguration` / `.memoraSheet(_:)` centralises detents, corner
radius, drag indicator and surface. The calendar and recording sheets use it.

## 5. Motion evidence

`docs/figma-work/video/`:

- `calendar-connect-84-53-cycle.mov` — genuine home tap → open → swipe down →
  reopen → `あとで設定する` close.
- `calendar-84-53-open-frames.png` (1.15–1.85 s, 50 ms apart).
- `calendar-84-53-swipe-close-frames.png` (3.55–4.25 s).
- `calendar-84-53-reopen-frames.png` (5.75–6.55 s).
- `calendar-84-53-button-close-frames.png` (8.25–8.95 s).
- `recording-sheet-cycle.mov` and `recording-sheet-cycle-frames.png` — the
  earlier recording sheet pass.
- `README.md`.

Observed: the background is stationary and dims in place, while only the native
sheet surface rises or falls. The iOS 26+ inset card adds its own scale while
rising; there is no second gray layer with its own animation, no flash and no
replaced background. The recording waveform frames use a synthetic level
fixture; the production meter is enabled, but a real microphone run remains a
device check.

The Figma mark has a two-second looping entrance (circle fade/blur, then two
bars grow from the leading edge). The app shows the settled static mark: a
looping entrance on a settings surface reads as a processing state, and the
static mark is the frame's stable state. This is recorded, not claimed as a
motion match.

## 6. Static evidence and tests

- `docs/figma-work/figma/calendar-connect-84-53.png` (Figma render).
- `docs/figma-work/after/calendar-connect-84-53.png` (real home tap).
- `docs/figma-work/after/compare-calendar-connect-84-53.png`.
- `docs/figma-work/after/overlay-calendar-connect-84-53.png`.
- `docs/figma-work/after/difference-calendar-connect-84-53.png`.
- `docs/figma-work/after/calendar-connect-a11y-393.png`.
- `docs/figma-work/after/calendar-permission-prompt.png` and
  `calendar-permission-denied.png`.
- `docs/figma-work/after/calendar-google-unavailable.png`.
- `RecordingMeterPolicyChecks` and `SplashTimelineChecks`: **passed**.
- `run-next-generation-checks.sh`: **exit 0** on the final build; the exact
  count is in `UI_FINAL_REPORT.md`.
- Standard SSIM with `skimage`: full frame **0.8634**, sheet **0.9076**, hero
  **0.9883**, content **0.8603**. The hero meets 0.98; the content is lowered
  by the SF Pro vs Inter glyph widths and the 3 pt card-edge difference.

Measured positions (393 × 852, logical points):

| Element | Figma | Implementation | Difference |
| --- | --- | --- | --- |
| Sheet top | 321 | 321 | 0 |
| Sheet card | 371 × 523 at x 11 | 377 × 523 at x 8 | +6 wide, 3 pt inset each side |
| Hero bottom | 525 | 526 | +1 |
| Title left / top | 36 / 553 | 36 / 554 | 0 / +1 |
| Row top / bottom 1 | 648 / 703 | 648 / 703 | 0 / 0 |
| Row top / bottom 2 | 712 / 767 | 712 / 767 | 0 / 0 |
| Content column | 323 | 323 | 0 |
| Title glyph width | 175 | 157 | −18 (font) |

## 7. Remaining checks

- The title/description are SF Pro, not Figma's Inter; the Japanese glyph
  advances are narrower (title 157 vs 175 pt). The row and card geometry is
  unaffected. A custom Japanese font was not added for one screen.
- The native card is 377 wide vs 371; the 8 pt screen inset vs 11 pt is the
  documented outer difference. The content itself is at the Figma edges.
- Real microphone waveform, VoiceOver, Japanese IME and a physical-device run
  are not verified. The calendar permission prompt, allow and deny paths were
  exercised in the simulator.
- Dynamic Type at accessibility-extra-large uses the `.large` sheet; the title
  wraps to two lines and the content fits. The Home screen itself has a
  pre-existing large-text overlap outside this screen's scope.
- The Figma mark's two-second loop is not reproduced; the static settled mark is
  used.
