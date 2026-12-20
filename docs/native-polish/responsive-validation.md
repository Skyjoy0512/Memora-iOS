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

## 2026-12-20 Folder grid/list responsive and warning review

Simulator/host review for the Library folder refresh; no physical device claim.

| Condition | Surface | Result |
|---|---|---|
| 375 pt (335 pt content), Light/Dark | Library root grid, pinned, list, selection, folder detail, folder chat | Baseline captures reviewed; 2-column grid, no clipping |
| 393 pt (353 pt content), Light/Dark | Same six folder surfaces | Baseline captures reviewed; 2-column grid, summary row and selection bar fit |
| 440 pt (400 pt content), Light/Dark | Same six folder surfaces | Baseline captures reviewed; 2-column grid keeps natural card width |
| Accessibility XXXL | Library root folder row, selection entry/exit | Dedicated E2E confirms single-column list row > 280 pt wide, height > 64 pt, no horizontal overflow |
| 320 pt / iPad wide | Grid column calculation | Host check confirms 1 column at 320 content and up to 6 columns on wide containers (iPad is not an enabled target in Project.json) |
| Reduce Motion | Grid/list switch | Uses no animation and keeps the same selection/search state |

Native-polish detector re-run on the final tree:
- UI audit: 100 findings unchanged from the accepted baseline — **0 blockers, 26 warnings, 74 accepted exceptions**.
- Copy audit: 2,663 UI strings, **0 blockers, 0 warnings** (10 advisory deslop-ja findings).
- Responsive audit: **0 blockers, 9 warnings**.
- Generation quality: 18 fixture cases, 0 failures.

Warning decisions:
- **Must fix**: none (0 blockers; no new finding was introduced by the folder grid/list, header, or selection bar).
- **Recommended fix**: none in this pass.
- **Intentional exceptions (74 accepted)**: bounded sheet/menu ScrollViews, export artwork/poster scale, fixed metric values and the single shared glass primitive; each remains documented by the detector contract. No rule was relaxed or globally excluded.
- **Warnings accepted with decision (26 + 9)**: `unvirtualized-list` warnings are bounded forms/menus/detail surfaces, not record lists (Library/Home/folder files continue to use lazy stacks); `safe-area-off` warnings are the intentional full-bleed camera/Bridge/reference surfaces and iMotion backdrop; the 9 responsive warnings are press/pull/zoom/Liquid Glass lens scale effects, not layout fixes.
- **False positives**: the existing accepted exceptions cover the detector's static-artwork/fixed-metric matches; none was silenced.
