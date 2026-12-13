# Sheet motion evidence

Recorded on the 393 × 852 iPhone 15 Pro-class simulator with the final Debug
build. The files are continuous simulator captures, not stills.

## Calendar connection sheet

`calendar-sheet-cycle.mov`

- Open frames: `calendar-sheet-open-frames.png` (5.30–6.45 s, 50 ms apart).
- Close frames: `calendar-sheet-close-frames.png` (8.40–9.35 s, 50 ms apart).
- Observed: the background is fixed and dims in place; only the native sheet
  surface rises and falls. There is no second gray layer with its own upward
  animation, and no flash or replaced background.
- The card is full width in the native sheet. The Figma frame is 371 pt wide
  with 11 pt side insets; that inset is the documented visual difference. The
  native sheet was chosen over an inset card because the inset card produced a
  second visible surface and its own transition.

## Recording sheet

`recording-sheet-cycle.mov` and `recording-sheet-cycle-frames.png`

- Observed: the same native sheet animation, no second gray layer. The sheet
  closes and reopens while the fake recording state stays alive.
- The waveform frames use a **synthetic level fixture** so the bar renderer can
  be seen; they are not microphone input. The production meter is enabled while
  the sheet is visible (`canShowInputMeter` no longer excludes the compact
  card), but a real microphone run is still required.
