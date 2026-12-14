# Layout and responsive behaviour

The Figma target is 393 pt. 375, 402, 430/440, and accessibility text are
supported by the same layout, not by a second set of fixed coordinates.

## Width

- Cards, rows, forms, sheets, and the primary CTA fill the parent's content
  width. Home cards use 16 pt; ordinary screens use `MemoraSpacing.screen`
  (20 pt); the calendar sheet uses 24 pt.
- Hug labels, pills, counts, icons, avatars, date tiles, and media. Fixed width
  is for an object with a real fixed size, never for a column.
- Never ship `361`, `323`, `345`, `167`, or an unconditional device width.
  Prefer `.frame(maxWidth: .infinity)` and let padding define the edge.
- Use `ViewThatFits` or a vertical fallback when a label and a control cannot
  share a row at accessibility sizes. Do not shrink the tap target.
- Long Japanese titles wrap with `lineLimit` + `fixedSize(horizontal: false,
  vertical: true)`. A primary action keeps its minimum 44 pt height.

## Height

- Avoid fixed heights on text containers and sheets. Measure content and use a
  detent; scroll when the content is taller than the detent.
- A bottom bar, tab row, and composer are laid out by the shared footer. Reserve
  their combined height as scroll clearance; do not hard-code a magic inset.
- A media view keeps its aspect ratio; it may have a fixed height only when the
  design's role requires it (hero, player, thumbnail).

## Sheets

On iOS 26+ a non-`.large` native sheet is an inset card: 377 pt wide with 8 pt
insets on a 393 pt screen, scaled by `377 / 393`. Do not compensate with a
content `scaleEffect` or a Figma column. At accessibility sizes use `.large`
and the design points directly. See `docs/FIGMA_FIDELITY_WORKFLOW.md`.

## Keyboard

The system owns keyboard avoidance. A focused composer stays above the
keyboard; the bottom tabs and capture controls hide while the keyboard is up.
Do not animate the composer and the keyboard with two competing springs.

## Verification sizes

375, 393, 440 (and 320 if the runtime supports it), Light/Dark, Large and AX
XXXL. Check that no title clips, the composer and FAB do not overlap, a sheet
can scroll to its last control, and a long Japanese string still wraps.
