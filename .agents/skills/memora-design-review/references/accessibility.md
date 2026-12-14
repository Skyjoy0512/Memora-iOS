# Accessibility

VoiceOver, Dynamic Type, Reduce Motion, Increase Contrast, and Switch Control
are part of the screen, not a later pass.

## Labels

- Every icon-only control gets an `accessibilityLabel` with a verb and a
  destination: 「議事録を検索」, 「設定を開く」, 「録音を停止」.
- Decorative glyphs, dividers, and the brand mark are
  `.accessibilityHidden(true)`.
- A composite row is one element with a combined value when its parts do not
  act independently. A row with a separate trailing menu keeps the menu as its
  own element.
- The selected tab carries `.isSelected`. A disabled action says why.
- A sheet's title is announced; do not add a second identical title element.

## Targets

- 44 × 44 pt minimum. A 20 pt glyph sits in a 44 pt hit area with
  `.contentShape(Rectangle())`.
- Spacing between adjacent targets is part of the target. Do not place two
  44 pt buttons with 0 pt gap in a crowded toolbar.

## Dynamic Type

- Use text styles or `@ScaledMetric`; no fixed UI font sizes.
- At AX XXXL, a horizontal label + control row becomes vertical if it cannot
  fit. A button keeps its full label and grows vertically.
- A sheet at an accessibility size uses `.large`; verify it can scroll to the
  last control.
- Do not truncate the only label on a primary action.

## Contrast and colour

- Text uses `MemoraPalette.textPrimary` / `textSecondary`, which meet 4.5:1 on
  the brand surfaces. Do not put secondary ink on an arbitrary tint.
- A control boundary uses `border` at 3:1; a status colour is never the only
  signal.
- Increase Contrast is part of `MemoraPalette`; do not bypass it with a literal
  colour.

## Reduce Motion

- Custom transitions check `accessibilityReduceMotion`.
- A streaming answer may update text without a reveal animation.
- A sheet still opens; it does not slide if motion is reduced? The system
  decides the sheet animation; do not override it.

## Verification

Run VoiceOver on Home, Library, a record, Ask AI, and Bridge settings. Check
that the reading order matches the visual order, a row announces its action, and
the tab selection is announced. Record what was checked on the simulator and
what needs a device.
