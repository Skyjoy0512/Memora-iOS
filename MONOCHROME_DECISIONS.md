# Monochrome Decisions

## MD-01: Native symbol, not a raster replacement

The new symbol is drawn once in SwiftUI from the exact 428×160 geometry. Screens
do not embed individual copies. The app icon and launch assets are generated from
the same geometry.

## MD-02: Neutral semantic palette, not a blanket grayscale filter

`MemoraPalette` keeps its semantic roles and switches to neutral values.
Functional red, warning, success, destructive, service logos, calendar colours
and user content are not converted to gray.

## MD-03: Static production mark

The old four-piece Assembly does not transfer to the three-part symbol.
Production uses the exact static symbol; motion candidates stay in the DEBUG
Design Lab until reviewed.

## MD-04: Wordmark preserved

The wordmark letterforms and case are unchanged. Only its ink follows the
monochrome palette.

## MD-05: Black-field app icon is the initial evaluation

The production icon is a 1024×1024 black field with the white symbol at 76%
width for both appearances. The white-field / black-symbol icon is a comparison
study only. No corner radius is baked in; iOS applies the mask.

## MD-06: Fixed geometric covers, stable selection

The eight project covers use only circles, horizontal rectangles, repetition and
negative space. The project UUID selects the cover; no title, content or user
image is read.

## MD-07: Old brand assets leave the bundle

The old four-colour covers, Assembly pieces, symbol variants, icon studies and
legacy motion atlas are removed from the app bundle. They remain recoverable
from `backup/pre-monochrome-brand` and Git history. The historical review packs
under `docs/brand/` are not imported by the app.

## MD-08: Functional colours keep their meaning

Recording red, errors, destructive actions, security warnings, success,
calendar colours, service logos, user images and business-document themes remain
coloured. The monochrome rule applies to the brand and its decorative system, not
to information that would lose meaning in gray.

## MD-09: The Design Lab is a comparison, not production wiring

Every `BrandLab*.swift` file is `#if DEBUG`. The lab can show Paper and
Monochrome palettes, icon occupancy studies, covers and motion candidates, but it
writes no setting and offers no apply action. Production uses the static mark.

## MD-10: The thinking row is still by default

`MemoraThinkingIndicator` uses `.still` in production. A quiet opacity pulse is
available but not required. The status line, not the mark, carries the state.
Reduce Motion suppresses visual movement without delaying work.

## MD-11: The widget uses a template copy of the same geometry

The widget target cannot compile the app catalog, so it carries a template SVG
of the same 428×160 geometry. Its container uses the neutral background; the ink
follows the widget colour scheme.

## MD-12: No merge or publication in this branch

The migration is complete on `design/monochrome-identity` for review. It is not
merged to `main` and nothing is published. Merge and release remain a human
decision after device and Liquid Glass review.
