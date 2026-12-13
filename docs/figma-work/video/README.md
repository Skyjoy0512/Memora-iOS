# Sheet motion evidence

Recorded on the 393 × 852 iPhone 15 Pro-class simulator (iOS 27.2) with the
final Debug build. The files are continuous simulator captures, not stills.

## Calendar connection sheet (`84:53`, responsive)

`responsive-calendar-sheet-375.mov`

- Open and close frames: `after/responsive-calendar-motion-375.png`
  (50 ms apart, 375 × 812 device).
- The recording starts on the Home screen after calendar access is revoked and
  opens the sheet by tapping the real `連携する` control; it is not opened
  during the splash.
- `after/responsive-calendar-open-375.png` is the settled open frame.

Observed: the background is fixed and dims in place; only the native sheet
surface moves. The sheet reaches its final top at 0.35 s and holds 773 px
(268 pt) for the rest of the open interval. The measured content-height update
does not cause a second detent jump. There is no second gray layer, flash or
replaced background.

The card is 377 × 546 at 8 pt insets on 393 (Figma 371 × 523 at 11 pt). The
content is laid out at the system width with a full-width hero and 24 pt
horizontal padding; there is no `393 / 377` scale or fixed 323 pt column. The
6 pt width and 23 pt height are the documented native presentation differences
in `UI_PRESENTATION_AUDIT.md`.

`calendar-connect-84-53-cycle.mov` is the earlier compensated pass (511 pt
detent and scaled content) kept for comparison, not evidence for the current
layout.

The Figma mark has a two-second entrance loop (`84:97`–`84:99`). The app shows
the settled static mark; a looping entrance on a settings sheet would read as a
processing state.

## Add sheet (`92:2916`)

`fab-add-sheet-cycle.mov`

- Open: `fab-add-sheet-open-frames.png` (1.00–1.80 s, 50 ms apart).
- Swipe close: `fab-add-sheet-close-frames.png` (3.35–4.05 s).
- The recording starts on Home and opens the sheet with the real plus control.
- The background dims in place while only the native inset sheet rises; no
  second gray layer or flash. The card is 377 × 267 at 8 pt insets.

## Recording sheet

`recording-sheet-cycle.mov` and `recording-sheet-cycle-frames.png`

- Observed: the same native sheet animation, no second gray layer. The sheet
  closes and reopens while the recording state stays alive.
- The waveform frames use a **synthetic level fixture** so the bar renderer can
  be seen; they are not microphone input. The production meter is enabled while
  the sheet is visible, but a real microphone run is still required.

## Reproduce a strip

```sh
xcrun simctl io <udid> recordVideo --codec=h264 --force cycle.mov
swift tools/video-frames.swift cycle.mov /tmp/frames 1.15 1.85 0.05
```

`tools/video-frames.swift` writes `000.png`, `001.png`, … and `manifest.txt`
with each timestamp.
