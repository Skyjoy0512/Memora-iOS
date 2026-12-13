# Sheet motion evidence

Recorded on the 393 × 852 iPhone 15 Pro-class simulator (iOS 27.2) with the
final Debug build. The files are continuous simulator captures, not stills.

## Calendar connection sheet (`84:53`)

`calendar-connect-84-53-cycle.mov`

- Open frames: `calendar-84-53-open-frames.png` (1.15–1.85 s, 50 ms apart).
- Swipe close: `calendar-84-53-swipe-close-frames.png` (3.55–4.25 s).
- Reopen: `calendar-84-53-reopen-frames.png` (5.75–6.55 s).
- `あとで設定する` close: `calendar-84-53-button-close-frames.png`
  (8.25–8.95 s).
- The recording starts on the Home screen and opens the sheet by tapping the
  real `連携する` control; it is not opened during the splash.

Observed: the background is fixed and dims in place; only the native sheet
surface moves. The iOS 26+ inset sheet adds its own scale while rising. There
is no second gray layer with its own upward animation, no flash and no replaced
background. The 50 ms strips are the motion evidence; a still alone is not.

The card is 377 × 523 at 8 pt insets (Figma 371 × 523 at 11 pt). The content is
laid out with the `393 / 377` inverse of the system's inset-sheet scale, so the
rendered content matches the Figma content geometry. The outer 6 pt width
difference is documented in `UI_PRESENTATION_AUDIT.md`.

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
