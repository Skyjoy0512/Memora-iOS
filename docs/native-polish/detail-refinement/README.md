# Detail refinement evidence — 2026-12-15

> Superseded in part 2026-12-16: the record detail's 要約 / 文字起こし / ノート
> tabs now scroll with the content instead of pinning, the root status-bar cover
> was removed globally so navigation material continues through the status bar,
> transcript readability/search controls and row chevrons were removed, speaker
> labels are larger, and Ask AI suggestion rows are hidden until a real ready
> summary exists (new-chat suggestions reveal bottom-up). The images below
> remain historical evidence of the earlier pinned-tab pass. 2026-12-19
> follow-up: the Xcode 27.3 / CoreSimulator mismatch was resolved (CoreSimulator
> 1215.3), so the touch-automation limitation below is historical; the existing
> `tests/` E2E runner and Bitrig Simulator Use now perform real simulator taps.

Simulator: iPhone 13 mini class (375 pt, `Memora-Composer-375-Nov29`, 1080×2340
video), Memora-Figma-393 and iPhone 18 Pro Max (440 pt) for responsive checks.
All recordings use the DEBUG-only `MEMORA_UI_PREVIEW` launch modes; no fixture
is compiled into Release. Sample records are the app's existing synthetic
`（サンプル）` content. Touch automation was not available on this host because
of the Xcode 27.3 / CoreSimulator 17.4 framework mismatch, so `after-scroll.mp4`
is the real SwiftUI `ScrollView` moving by a programmatic scroll animation in
response to the debug hook, not a finger gesture.

## Before / after

- `before-transcript-light.png` — baseline transcript top from the 50 ms frame
  before scrolling in `before-scroll.mp4`. Speaker and timestamp baselines are
  visibly offset.
- `after-pinned-light.png` / `after-pinned-dark.png` — same sample record after
  the fix, scrolled to the pinned tab state. The navigation bar + pinned tabs
  share the system bar material and the first row is not clipped by an opaque
  strip; timestamps align with speaker labels.
- `before-pinned-light.png` / `before-pinned-dark.png` and
  `before-after-pinned-light.png` / `before-after-pinned-dark.png` — direct
  baseline/after comparison. The baseline's opaque tab band hard-clips `00:18`
  at its lower edge; the after state shows the translucent system material.
- `after-transcript-long-light.png` and
  `after-transcript-long-pinned-light.png` — debug-only long fixture,
  in-memory (never persisted), showing `59:58`, `1:00:00`, `1:01:01`,
  `100:00:00` with a long speaker name and uncertain speaker row. Time columns
  share one left edge and width; body/speaker columns stay aligned.
- `after-pinned-light-393.png` — 393 pt standard phone.
- `after-transcript-long-pinned-440.png` — 440 pt large phone; title/row wraps
  adapt and all four long rows fit above composer. With shorter wrapped content
  the section header naturally sits below the navigation bar rather than
  pinning at the very top.
- `after-transcript-long-ax-light.png` — 375 pt at AX XXXL Dynamic Type. Title,
  metadata, folder and primary `質問する` action remain readable/reachable in
  the detail header; the long transcript's scrolled rows at AX are covered by
  the layout contract checks rather than a captured row screenshot.

## Scroll video

`before-scroll.mp4` (14.97 s) and `after-scroll.mp4` (16.02 s) were captured
with direct `simctl io recordVideo --codec h264` and extracted at 50 ms frames
with AVFoundation (`AVAssetImageGenerator`). Frame-change bursts in the after
recording: OS open 22–30, splash fade 86–94, root reveal 104–109, section
switch/scroll 188–227. The scroll motion spans ~31 frames (≈1.6 s) matching the
debug hook's `easeInOut(duration: 1.6)` animation; it is a simulator animation
and not a frame-rate/device claim. Content moves continuously behind the
navigation bar and pinned tab material without an opaque jump or clipped strip.
