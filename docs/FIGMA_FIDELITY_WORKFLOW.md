# Figma MCP → SwiftUI fidelity workflow

This is the repeatable procedure used for the Calendar / Connect screen
(`84:53`) on `Work_v2`. It exists so a later screen is not reconstructed from a
screenshot or an unapproved frame. The Figma file is the specification only
when `node.devStatus.type` is `READY_FOR_DEV`.

## 0. Environment check

Record these before touching a screen:

- OpenCode version and the active model/provider (the harness reports both;
  `tools.opencode.models` confirms the model id).
- The Figma MCP server is present in the tool catalog (56 tools in the session
  used for this screen). `tools.Figma.whoami` confirms the connection; it
  returned a Full seat with code layers and specs enabled.
- A screenshot returned by `get_screenshot` or `get_design_context` is visible
  to the model. If it is not, stop; do not implement from metadata alone.
- The app builds before the change, so a later failure is attributable.

The Figma MCP arrives through Bitrig's OpenCode shim. It is not listed in
`~/.config/opencode/opencode.jsonc`, so absence from that file does not mean the
MCP is missing. Use the tool catalog, not the config file, as the source.

## 1. Open a file session and read the Dev Status

```
create_session(fileKey)
use_figma(sessionId, fileKey, read-only script)
```

The read-only script must switch to the node's page before reading:

```js
const node = await figma.getNodeByIdAsync("84:53");
let page = node;
while (page.type !== "PAGE") page = page.parent;
await figma.setCurrentPageAsync(page);
return {
  id: node.id,
  devStatus: node.devStatus,
  width: node.width,
  height: node.height,
  descendants: node.findAll(() => true).length
};
```

`node.devStatus` is the property; `figma.getDevStatusAsync()` does not exist.
For `84:53` it returned `{ type: "READY_FOR_DEV" }`. `get_metadata` does **not**
include the status, so it cannot decide approval.

Only `READY_FOR_DEV` frames are implementation targets. Do not infer approval
from a frame name, position, a previous prompt, or the Archive page. If the
status is missing or not ready, record it and stop.

## 2. Acquire the data in this order

1. `use_figma` (read-only): status, exact geometry, text, fonts, radii, fills,
   strokes, effects and the descendant count.
2. `get_metadata`: a cheap inventory hint. It is allowed to return only the
   frame with no children (it did for `84:53`). Never use it alone to infer the
   screen; `get_design_context` and `use_figma` are authoritative.
3. `get_design_context` with `clientLanguages: "swift"` and
   `clientFrameworks: "swiftui"`, plus `skillNames` for
   `figma-design-to-code,figma-swiftui`. The React/Tailwind output is a
   structural reference, not source.
4. `get_screenshot`: the visual target. Keep the PNG in
   `docs/figma-work/figma/`.
5. `get_variable_defs`: map HIG tokens (for example `Labels/Secondary`) to
   `Color.secondary`/`Color(.separator)` rather than literals. Project tokens
   still win when they already cover the slot.
6. `download_assets` (or the `assetPathPrefix` URLs from the design context via
   `curl`). Save raw exports under `/tmp`, then add unique named sets to
   `Assets.xcassets`. Never ship a temporary Figma URL, never use the
   full-frame home screenshot as a background, and never use a GLASS node's
   export as an image.
7. `get_motion_context` with `recursive: true` when the context reports motion.
8. `get_interaction_context` when the frame has prototype wiring; `84:53`
   reported `0/0`, which is recorded rather than guessed.

For `84:53` the verified facts were: 393 × 852, 47 descendants, a 371 × 523
sheet at `(11, 321)` with radius 30, a 204 pt hero, two 56 pt provider rows at
radius 16, and a two-second mark timeline on `84:97`–`84:99`.

## 3. Decide what each layer is

- System chrome (status bar, home indicator, keyboard) is omitted.
- A bottom card is a native `.sheet`, not a drawn card with a transition.
- A real EventKit/Google/Apple service is never faked. A row that has no
  service keeps the approved label and explains the absence in an alert.
- Assets are used at the exact slot and aspect; a gradient raster is used as a
  fill at the node's aspect, not re-created approximately unless it is a simple
  native gradient.
- If a font family is not shipped by the app, use the system font and record
  the width difference. Do not add a large custom font for one screen.

## 4. Native sheet geometry on iOS 26+

On the 393 × 852 simulator, a non-`.large` native sheet is an inset card:
377 pt wide with 8 pt screen insets, and the system scales the content by
`377 / 393`. The card is 523 pt tall when the content area is 511 pt plus the
34 pt bottom safe area. That is why a full-width assumption is wrong.

To keep the Figma card's rendered geometry:

- `presentationDetents([.height(511)])`, `presentationCornerRadius(30)`,
  `presentationDragIndicator(.hidden)`.
- Multiply design points by `393 / 377` so the content renders at the Figma
  geometry inside the 377 pt card.
- Ignore the bottom safe area for the compact card and give the content the
  design's 18 pt bottom padding, otherwise the footer sits too high.
- At an accessibility size, use `.large` (full width, no inset/scale) and do
  not apply the compensation; the content uses the design points directly.
- Record the 377 vs 371 card width and the 8 vs 11 pt screen inset. The content
  column is aligned to 35 pt, but the card's outer edge is 3 pt wider per side.

Do not compensate by drawing a card inside a `.fullScreenCover`, a custom dim,
or a `move(edge: .bottom)` transition. The system owns the dim, drag, snap,
keyboard and dismissal.

## 5. Verification

First verify `node.devStatus` with a read-only `use_figma` call again (approval
is not inferred from older notes). Capture from a normal launch, after the home
has settled, and open the sheet by tapping the real home control (do not open it
during the splash). Use Bitrig Simulator Use (`tools.bitrig.simulator_exec`) for
taps/swipes/screenshots on the built-in simulator, or the existing `tests/` E2E
runner on a dedicated Xcode simulator for reproducible captures of the
Bitrig-built app; `idb` is not installed in this workspace.

- Static: reference, implementation, side-by-side, 50 % overlay, amplified
  difference, component position table and SSIM.
- Position target: ±2 pt for major elements whose rendering is not font-,
  photo- or system-owned.
- SSIM target: 0.98+ for a like-for-like static region. Report whole-screen
  SSIM separately when the background/sample state differs; never call it a
  pass.
- Motion: `simctl io recordVideo` for open, swipe-close and reopen; extract
  50 ms frames with `tools/video-frames.swift`; check that the background is
  fixed and that only the native sheet surface moves. A still is not motion
  evidence.
- Real permission prompts: reset with `simctl privacy reset calendar <bundle>`,
  then allow and deny. Capture both outcomes. A real prompt is not a fixture.
- Build Debug and Release, run the full check script, and record the exact
  failures. Do not edit or disable a stale test to make the run green. Reserve
  visual regression baselines for minimal reviewed fixtures; never auto-update
  baselines to pass.

## 6. Persist the result

- Commit the code, assets, screenshots and docs in meaningful units.
- Update `docs/UI_PRESENTATION_AUDIT.md`,
  `docs/figma-work/UI_VISUAL_VALIDATION.md` and
  `docs/figma-work/UI_FINAL_REPORT.md` with measured values, not claims.
- Push the branch, then run `bitrig preview -platform iOS` so the user's
  preview matches the commit.
- Leave the simulator in the normal content size and reselect the real device
  appearance after accessibility captures.
