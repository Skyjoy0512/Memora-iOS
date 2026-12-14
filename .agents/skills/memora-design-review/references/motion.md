# Motion

Motion explains a state change. It is not a background decoration.

## Use

- The native push, sheet, and dismissal transitions.
- The tab lens moving between selections, with the same timing on tap, drag,
  hold, and quick action.
- A short reveal of reading text on first appearance, without moving layout.
- A bounded arriving tail while an answer streams; settled history does not
  reanimate.
- `InteractionFeedback` selection haptics.

## Do not

- Animate every card or row in on appearance.
- Bounce, parallax, pulse, or float without a state change.
- Keep a decorative animation running forever.
- Put a custom transition on a native sheet or a second animation on a modal.
- Let a streaming answer reflow the whole message list.
- Move scroll position on its own.

## Reduce Motion

Every custom animation checks `@Environment(\.accessibilityReduceMotion)` and
falls back to no motion or a crossfade. The tab lens still changes state; it
does not travel. A progress bar may update value without animating.

## Evidence

A still image does not prove motion. Record open, drag, close, and reopen with
`xcrun simctl io recordVideo`, extract 50 ms frames, and check that the
background stays fixed and only the intended surface moves. Store the recording
under `docs/native-polish/video/`.
