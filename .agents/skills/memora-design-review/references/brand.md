# Memora brand

Monochrome 1.0 is the production identity. Read `docs/BRANDING.md` for geometry
and source frames. The short version:

- Symbol: one circle, two horizontal bars of unequal length, black or white.
  Never redraw it piecewise, recolour it, round it, shadow it, or rebuild it as
  `Text`.
- Wordmark: the supplied outlined `memora` letterforms. Never rebuild it with a
  font. It is static.
- Canvas: `#F8F8F8` light / `#212121` dark. Surfaces: `#FFFFFF` / `#2C2C2C`.
  Ink: `#141414` / `#FFFFFF`. Use `MemoraPalette`, not literal hex.
- Functional colour (danger, warning, success, calendar, service logos,
  user content) is not brand colour and does not become gray.
- `AccentColor` is black in light, white in dark. One tint for interaction; it
  is not decoration.

## Protected surfaces

- Home / Library / Ask AI order and icon-only tabs.
- The Liquid Glass selection lens, its moving edge clip, and the filled glyph
  state.
- The sidebar wordmark and width (`min(320, 74.5%)`).
- Recording start/stop, the live meter, and the sheet geometry.
- Ask AI composer, model sheet, attachment sheet, and citation treatment.
- Approved Figma frames. A generic rule never overrides one.

## Allowed change

Spacing, alignment, hierarchy, redundant copy, duplicated containers, unused
icons, state coverage, and accessibility can change. Brand artwork, tab order,
navigation model, and approved compositions need explicit approval.

## Gradients, glass, and colour

Liquid Glass is native and belongs to the system. A monochrome gradient is not
automatically slop; a decorative purple-to-blue gradient is. Keep an approved
gradient when it carries the brand or an image; do not add one to make a screen
feel finished.

Service identity uses the bundled official logo (`AIPluginIconView`,
`ProviderLogo`). Device calendar is EventKit and must not borrow Google
Calendar branding. Interface glyphs stay Lucide (`MemoraIcon`).
