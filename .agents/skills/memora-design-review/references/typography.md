# Typography

Use `MemoraTypography`. The point sizes are defaults; every role scales with the
system.

| Role | Token | Use |
|---|---|---|
| Display | `.largeTitle.weight(.semibold)` | Launch, rare editorial moment |
| Screen title | `.title.weight(.semibold)` | One body title on a reading screen |
| Section | `.title3.weight(.semibold)` | A real section boundary |
| Body | `.body` | Reading and controls |
| Section secondary | `.subheadline` | Supporting row text |
| Metadata | `.footnote` | Date, duration, count, source |
| Caption | `.caption` | The smallest label, not body copy |

## Rules

- One title per screen: the navigation title or the body title, not both.
- Hierarchy comes from size, weight, colour, and space—not from repeating the
  same heading at two sizes.
- Use weight `.semibold` for a heading; avoid bolding a whole sentence or a
  paragraph. Reading text uses `.primary` ink, metadata `.secondary`.
- Japanese body line spacing follows `MemoraTypography.readingLineSpacing`
  (6 pt) or `editorialLineSpacing` (8 pt) for serif editorial prose. Do not
  hand-tune line height per screen.
- Never use a fixed `.font(.system(size:))` for UI text. If a canvas, poster,
  share card, or video needs a fixed design size, mark it as artwork and keep it
  out of the Dynamic Type path.
- `.minimumScaleFactor` is not a substitute for wrapping. Japanese labels wrap
  with `lineLimit` + `fixedSize(horizontal: false, vertical: true)`.
- Numerals that change in place (timer, level, price, percent) use
  `.monospacedDigit()`.
- Use the real ellipsis `…`, not `...`.
- Do not use tracking or all-caps eyebrow labels for ordinary UI; the approved
  infographic canvas is artwork and is exempt.
- Readings that mix scripts should keep the Japanese face; do not switch a
  heading to a Latin-only font for style.

## Reading screens

The summary body, transcript, document, and Ask AI answer are reading
surfaces. Aim for 2–3 sentences per paragraph, one topic per paragraph, and a
measure no wider than `MemoraSpacing.readingWidth`. Bold only the short phrase a
person would scan for: a decision, date, owner, or change.
