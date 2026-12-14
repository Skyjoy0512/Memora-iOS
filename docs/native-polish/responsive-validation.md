# Responsive validation

Date: 2026-12-14
Devices: iPhone 18 Pro Max (440 pt class), Memora-Figma-393, Memora-Composer-375.
Simulator only; no physical device.

## Matrix

| Condition | Surface | Result |
|---|---|---|
| 375 pt, Light | Home, Library, Ask AI, folder, Knowledge, sidebar, Settings, AI model | Passed visually; see `after/*-375.png` |
| 393 pt, Light | Bridge pairing sheet (disconnected) | Passed visually; `after/bridge-pairing-393.png` |
| 440 pt, Light | Home, Library | Passed; content fills, no clipping; `after/home-440.png`, `after/library-440.png` |
| 375 pt, Dark | Home, Library, Ask AI | Passed; `after/home-dark-375.png`, `after/library-dark-375.png`, `after/askai-dark-375.png` |
| 375 pt, AX XXXL, Dark | Home, Ask AI | Found and fixed two layout breaks; see below; `after/home-ax-dark-375.png`, `after/askai-ax-dark-375.png` |
| Keyboard | Composer | Not Run in this pass |
| Reduce Motion | Tab lens, sheets | Existing code checks `accessibilityReduceMotion`; a Reduce Motion recording was Not Run |
| VoiceOver | Main flow | Not Run |
| 320 pt | All | Not available in the current runtime; Not Run |

## AX XXXL findings

### Home calendar card

Before: the 42 pt date tile clipped its month/day, the title wrapped inside a
narrow column, and the trailing capsule showed 「連…」.

After:

- the date tile keeps a fixed 8/18 pt label because it is a 42 pt object, not
  body copy; the text now fits and the tile has an accessibility label;
- at an accessibility size the card switches to a vertical layout: date + title
  on top, a full-width 「連携する」 capsule below;
- the event title at an accessibility size is no longer limited to two lines.

### Home section heading

Before: 「会議ノート」 and 「日付順」 shared one row; the title split into
「会議 / ノート」.

After: at an accessibility size the heading and the sort label stack vertically.

### Ask AI empty state

Before: three large suggestion rows were pushed under the composer; the third
was cut.

After:

- the expanding spacers become fixed 20/16 pt gaps at an accessibility size;
- only the first two suggestions are shown at an accessibility size, so no row
  is half-hidden behind the composer;
- the list remains scrollable and the composer keeps its full width.

The 375 pt AX screenshots are stored in `after/`. The two visible suggestion
rows are fully above the composer; the empty state remains scrollable.

## Motion evidence

`video/tab-switch-375.mov` is a 4 s simulator recording of Home → Library →
Ask AI → Home. Frames at 50 ms are under `video/frames/`. The Liquid Glass lens
moves between the tab centers and the background stays fixed. This is simulator
motion evidence; device frame rate, haptics, and Reduce Motion were not recorded.

## Fixed dimension audit

`bash tools/checks/run-responsive-layout-checks.sh` reports 0 blockers. It
allows the export canvases (960 × 540 slide, 720 pt poster) and rejects a
fixed screen-width column or `UIScreen.main`. Nine `scaleEffect` uses are
intentional press/pull/zoom/lens effects and are recorded as warnings.

## Not verified

- Dynamic Type on the record detail, transcript, Bridge form, and Knowledge
  detail at AX XXXL.
- Keyboard + composer at AX XXXL.
- iPad, landscape, iPhone Duo.
- Reduce Motion recording (the code path exists; no video).
