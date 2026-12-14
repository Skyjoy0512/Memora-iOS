# Native iOS behaviour

The app uses iOS 26 APIs and builds against the iOS 27 SDK. Prefer the system
control, then the native presentation, then a small custom surface.

## Structure

- `NavigationStack` for drilling in; `TabView` for the three places. Tabs are
  places, never actions.
- Top-level screens use an inline navigation title as they do today; do not add
  a second large title in the body.
- Lists are `List` or `ScrollView` + `LazyVStack`; settings are `Form` or the
  project's `MemoraForm`. Do not rebuild inset-grouped rows by hand.
- Sheets are native `.sheet`. A bottom card is not a full-screen cover. Use
  `presentationDetents`, `presentationDragIndicator`, `presentationCornerRadius`,
  `presentationBackground`, and `presentationBackgroundInteraction`.
- A full-screen cover is only for a genuinely full-screen surface (auth,
  camera, call, photo viewer, marketplace detail).
- Respect safe areas. Full-bleed media may ignore them; controls may not.

## Controls

- `Button`, `Toggle`, `Picker`, `Menu`, `Stepper`, `ShareLink`,
  `confirmationDialog`, `alert`, `swipeActions`, `contextMenu`. Style the
  label, not a lookalike.
- Icon-only controls need an accessibility label and a 44 pt target.
- Destructive actions use the destructive role. Confirm only when the loss is
  real and not trivially reversible.
- Do not hand-build a grabber, dim layer, keyboard avoidance, or sheet
  transition.
- Do not put a `Menu` in place of a native picker when the choice is a value.

## Gestures

- Keep edge-swipe back. A custom back button must not disable it; verify with a
  real swipe. If a screen hides the system back button, either restore the
  gesture or present the screen as a sheet where the gesture is not expected.
- Keep interactive dismiss on sheets unless the task would lose data; then use
  `interactiveDismissDisabled` and explain why.
- Swipe actions belong to `List` rows. Do not attach a horizontal drag gesture
  to a scroll view.
- Long-press menus use `contextMenu` or the project's existing tab interaction;
  do not invent a second long-press meaning on the same control.

## Feedback

- `InteractionFeedback` / `.sensoryFeedback` for selection and completion, not
  every tap.
- A disabled control explains why nearby, not through a toast after the tap.
- Loading, empty, error, offline, and retry states are part of the screen.

## System-owned surfaces

Status bar, home indicator, keyboard, share sheet, photo picker, mail composer,
permission prompts, and the app switcher are not drawn by the app. A Figma
mockup that includes them is evidence, not a screen to rebuild.

## Debug surfaces

Anything under `#if DEBUG` must not be reachable in Release. Content-size,
appearance, and network fixtures belong in Settings › 診断とプレビュー, not in
the ordinary path.
