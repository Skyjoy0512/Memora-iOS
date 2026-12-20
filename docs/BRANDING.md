# Memora brand

Current production identity (2026-12-20): the monochrome **full mark** — six
rectangular bars arranged as three pairs with one circle — and its **compact
mark** — two vertical bars with one circle — in black or white only. The
wordmark keeps the supplied outlined lower-case `memora` letterforms and is
never rebuilt with SwiftUI `Text`.

The app canvas is neutral: `#F8F8F8` / `#212121`, with white or `#2C2C2C`
surfaces and near-black or white ink. Functional red, warning, success,
destructive, service-logo, calendar and user-content colours are not part of the
brand and are not converted to gray. Liquid Glass, navigation, recording,
transcription, summaries, Ask AI and the widget layouts are unchanged.

## Source of record

- Figma file `EoiMnxa7Htd1wSWobEjYCP`: `Work_v2` new-logo frames (full black /
  white, compact black) and `Brand` SVG references supplied 2026-12-20.
- `docs/brand/memora-brand-v1/` and `docs/brand/memora-brand-v22/` remain
  historical review packs. Their four-colour artwork is not bundled in the app.
  The previous 428×160 circle-plus-two-bar mark is retained only in Git history
  and DEBUG comparison records.
- `tools/checks/test_sidebar_brand_assets.py` guards the production marks,
  launch assets, app icon and neutral palette.
- `tools/checks/test_brand_lab_assets.py` guards the DEBUG Design Lab and its
  comparison assets.

## Geometry

The full mark is a 552×120 artboard:

| Piece | Geometry |
|---|---|
| Left pair | `x 0`, `x 70`, `y 0`, `50 × 120` |
| Middle pair | `x 144`, `y 0` and `y 70`, `120 × 50` |
| Right pair | `x 288`, `x 358`, `y 0`, `50 × 120` |
| Circle | centre `492,60`, radius `60` |

The compact mark is a 264×120 artboard:

| Piece | Geometry |
|---|---|
| Left pair | `x 0`, `x 70`, `y 0`, `50 × 120` |
| Circle | centre `204,60`, radius `60` |

Both marks keep their piece spacing and proportions exactly. There is no
gradient, shadow, outline, rotation, rounding or per-piece colour.

`MemoraSymbol` draws both geometries once with `Canvas`; screens never redraw or
recolour individual pieces. It offers `.full` (default) and `.compact`
variants plus `.automatic` (black in light, white in dark), `.black` and
`.white` styles. `MemoraBrandTokens` holds the 552:120 and 264:120 ratios, the
176pt Ask AI empty-state full width, 28pt compact inline/thinking width, 184pt
launch and auth full width, 40pt compact calendar-badge width and 60% compact
app-icon width. Layout padding owns the surrounding air.

## Palette

| Role | Light | Dark |
|---|---|---|
| Background | `#F8F8F8` | `#212121` |
| Secondary background | `#EEEEEE` | `#2C2C2C` |
| Card / elevated | `#FFFFFF` | `#2C2C2C` / `#333333` |
| Primary text | `#141414` | `#FFFFFF` |
| Secondary text | `#666666` | `#B3B3B3` |
| Border | `#DDDDDD` | `#404040` |
| Action | `#141414` | `#FFFFFF` |
| Action label | `#FFFFFF` | `#000000` |
| Selection | `#E7E7E7` | `#404040` |
| Focus | `#404040` | `#C7C7C7` |
| Danger | `#A04335` | `#F0A18E` |
| Warning | `#805900` | `#EBC670` |
| Success | `#466B48` | `#9BC79A` |

Text meets 4.5:1 on the background, card, selection and elevated surfaces.
Control borders use `#808080` where a 3:1 boundary is required. `AccentColor`
is black in light and white in dark, so system tinted controls follow the brand
without a separate blue.

## Placement

| Place | Artwork |
|---|---|
| Sidebar header, top left | Wordmark alone, 97pt wide |
| Ask AI empty state | Full mark, 176pt wide, faint |
| Ask AI thinking row / answer action row | Compact mark at 28pt width |
| AI settled answer | Compact mark at 28pt width on the actions row |
| AI share card | Wordmark alone on a neutral card |
| Launch screen and first frame | Full mark, 184pt wide, centred 27pt above screen centre |
| Auth screen | Full white mark, 184pt wide, above the 97pt wordmark |
| Calendar connection badge | Compact mark, 40pt wide, inside the 76pt white circle |
| Home screen | Recommended app icon: white field / black compact mark in light, black field / white compact mark in dark, mark at 60% width |
| Project list rows | Compact cover from eight monochrome geometric compositions |
| Today / Ask AI / Project widgets | Compact template mark on the neutral container |
| App icon comparisons | 32% reference in Figma; DEBUG 70/76/82% occupancy studies |

The wordmark and mark are not shown together except on the auth screen, where
the approved Figma login stack places the full mark above `memora`. Interface
glyphs remain Lucide; provider logos keep their official colours.

## Launch

`Project.json` sets `UILaunchScreen.UIImageName` to `MemoraSymbol` and its
background to `MemoraLaunchBackground` (`#F8F8F8` light, `#212121` dark).
`MemoraSymbol.imageset` carries transparent full-mark rasters at 184×40 pt
(1x/2x/3x) for light and dark. `MemoraSplashView` continues the same full mark
and fades out in 0.32s; it never waits on the timer, does not receive touches,
and disappears at once under Reduce Motion. The splash timeline opens the
circle then reveals the three bar pairs from left to right.

## App icon

`AppIcon.appiconset` uses the supplied recommended SVG geometry at 1024×1024:
white field with black compact mark for light appearance and black field with
white compact mark for dark appearance, both at 60% width (614.4×279.27 mark
box at `204.8, 372.36`). iOS applies the mask; no corner radius is baked in.
The 32% reference and 70/76/82% occupancy studies stay in the DEBUG Design Lab
and are not production inputs.

## Motion

Production uses the exact static mark. `MemoraThinkingIndicator` offers
`.still` and a quiet `.pulse` that only changes opacity; `.still` is the
production default. The old four-piece Assembly and the old motion atlas are
removed. `MemoraBrandMonochromeMotion` is a DEBUG-only comparison of Origin,
Accumulation, Retrieval and Synthesis across the full mark's seven pieces; it
is not wired into a production state. Reduce Motion suppresses visual movement
but never delays recording, saving, search or the arrival of answer text.

## Brand Design Lab

Settings › 診断とプレビュー › 状態と復旧UIを確認 › ブランド・デザインラボ
keeps the review record: both marks at production sizes, the app-icon studies,
the Paper and Monochrome palettes, typography, the eight covers, the DEBUG
motion candidates, the review gates and the 30-item decision register. It
writes no setting and offers no apply action. The production contract is this
document, `DESIGN.md` and the two brand checks below; earlier identity research
lives in Git history.

## Verification

```sh
python3 -B tools/checks/test_sidebar_brand_assets.py
python3 -B tools/checks/test_brand_lab_assets.py
python3 -B tools/checks/test_design_tokens.py
bash tools/checks/run-splash-timeline-checks.sh
bitrig build -destination 'generic/platform=iOS Simulator'
bitrig preview -platform iOS
```

Inspect the launch mark, auth stack, sidebar wordmark, Ask AI empty state and
thinking row, an answered response action row, calendar badge, Home tab bar and
home-screen icon in both appearances. Compilation alone is not visual
validation; the simulator does not prove Liquid Glass rendering, real-device
masking, VoiceOver order or performance.
