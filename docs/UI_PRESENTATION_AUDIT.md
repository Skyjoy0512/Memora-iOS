# Memora — presentation audit and motion validation

Date: 2026-12-14. Branch `fix/native-sheet-fidelity`, base `fb3ca455`.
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
  snap, background interaction and dismissal. The responsive content is
  measured once and the detent does not jump after it appears.
- No custom dim, no `fullScreenCover`, no `move(edge: .bottom)` and no second
  surface animation.
- `.memoraSheet` applies a detent measured from the sheet content (535 pt at
  393), corner radius 30, hidden drag indicator and the card surface. The
  detent switches to `.large` at accessibility text sizes and the content
  scrolls there.
- On iOS 26+ the non-`.large` sheet is a 377 pt inset card with 8 pt screen
  insets. It is laid out at the system width: the hero fills the card, the
  content is inset 24 pt and fills the remaining width. There is no
  `393 / 377` content scale and no fixed 323 pt column. The measured content
  height owns the detent instead of a fixed 511 pt value, so the card is
  377 × 546 at 393 rather than Figma's 371 × 523. The 6 pt width and 23 pt
  height are documented native differences; the internal layout stays within
  4 pt of Figma after the 23 pt card-top shift.
- The hero uses the exported ambient-gradient image, the Apple and Google
  calendar assets, the shared `MemoraSymbol`, and a 186 pt rail. The image is
  clipped to the hero and the badges keep their 62/76/62 pt sizes.
- `Appleカレンダー` calls the real `CalendarService.requestAccess()`; a denial
  shows a native alert with `設定を開く`. `Googleカレンダー` explains that the
  service is not connected. No fake success state is created.
- `あとで設定する` dismisses the sheet. Swiping the sheet down is the native
  dismissal path.

## 4. Presentation inventory

| Surface | Presentation | Verdict |
| --- | --- | --- |
| Calendar connection card | Native `.sheet`, measured compact detent (535 pt at 393) / `.large`, 30 corner | Fixed |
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
- `responsive-calendar-sheet-375.mov` — current responsive sheet, real Home tap
  → open → `あとで設定する` close.
- `after/responsive-calendar-motion-375.png` — 50 ms frames from that video.
- `recording-sheet-cycle.mov` and `recording-sheet-cycle-frames.png` — the
  earlier recording sheet pass.
- `README.md`.

Observed: the background is stationary and dims in place, while only the native
sheet surface rises or falls. The iOS 26+ inset card adds its own scale while
rising; there is no second gray layer with its own animation, no flash and no
replaced background. The responsive sheet reaches its final top at 0.35 s and
holds the same 773 px (268 pt) top for the rest of the open interval; the
measured content-height update does not produce a second detent jump. The
recording waveform frames use a synthetic level fixture; the production meter
is enabled, but a real microphone run remains a device check.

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
- `docs/figma-work/after/responsive-home-393.png`,
  `responsive-calendar-393.png`, `responsive-sidebar-393.png`,
  `responsive-discard-393.png`.
- `docs/figma-work/after/responsive-home-375.png`,
  `responsive-calendar-375.png`, `responsive-sidebar-375.png`,
  `responsive-discard-375.png`.
- `docs/figma-work/after/responsive-home-440.png`,
  `responsive-calendar-440.png`, `responsive-sidebar-440.png`,
  `responsive-discard-440.png`.
- `docs/figma-work/after/compare-responsive-calendar-84-53.png` and
  `difference-responsive-calendar-84-53.png` — Figma vs the current 393
  implementation; the difference image is amplified 3× for visibility.
- `docs/figma-work/after/calendar-permission-prompt.png` and
  `calendar-permission-denied.png`.
- `docs/figma-work/after/calendar-google-unavailable.png`.
- `RecordingMeterPolicyChecks` and `SplashTimelineChecks`: **passed**.
- `run-next-generation-checks.sh`: **exit 0** on the final build; the exact
  count is in `docs/figma-work/UI_FINAL_REPORT.md`.
- Standard SSIM with `skimage`: full frame **0.8634**, sheet **0.9076**, hero
  **0.9883**, content **0.8603**. The hero meets 0.98; the content is lowered
  by the SF Pro vs Inter glyph widths and the 3 pt card-edge difference.

Measured positions (393 × 852, logical points):

| Element | Figma | Implementation | Difference |
| --- | --- | --- | --- |
| Sheet top | 321 | 298 | −23 (content-height detent) |
| Sheet card | 371 × 523 at x 11 | 377 × 546 at x 8 | +6 wide, +23 tall |
| Card bottom | 844 | 844 | 0 |
| Hero bottom | 525 | 506 | −19 |
| Row 1 top | 648 | 623 | −25 |
| Row 2 top | 712 | 685 | −27 |
| Content column | 323 | 329 | +6 (24 pt padding in 377) |
| Title glyph width | 175 | 157 | −18 (font) |

Relative to the card top the internal layout is close to Figma: hero 208 vs
204 pt, row 1 at 325 vs 327, row 2 at 387 vs 391. The card is taller because
the native sheet includes the bottom safe area and lays content out unscaled.
The removed `sheetScale` compensation is what used to hide that 23 pt
difference; it was removed so the sheet does not shrink its content on a
different iPhone width.

## 7. Remaining checks

- The title/description are SF Pro, not Figma's Inter; the Japanese glyph
  advances are narrower (title 157 vs 175 pt). The row and card geometry is
  unaffected. A custom Japanese font was not added for one screen.
- The native card is 377 wide vs 371; the 8 pt screen inset vs 11 pt is the
  documented outer difference. The content itself is at the Figma edges.
- Real microphone waveform, VoiceOver, Japanese IME and a physical-device run
  are not verified. The calendar permission prompt, allow and deny paths were
  exercised in the simulator.
- Dynamic Type at AX XXXL uses the `.large` sheet. The title and provider names
  wrap, the hero scrolls away with the content, and a real swipe reaches
  `あとで設定する`; no content is truncated by a line limit. The composer height
  also scales so its single line stays inside the glass capsule.
- The Figma mark's two-second loop is not reproduced; the static settled mark is
  used.
