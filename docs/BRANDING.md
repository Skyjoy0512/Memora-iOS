# Memora brand

Current production identity: **Monochrome 1.0**, adopted 2026-12-12. The brand is
one circle and two horizontal bars of unequal length, in black or white only.
The wordmark keeps the supplied outlined lower-case `memora` letterforms and is
never rebuilt with SwiftUI `Text`.

The app canvas is neutral: `#F8F8F8` / `#212121`, with white or `#2C2C2C`
surfaces and near-black or white ink. Functional red, warning, success,
destructive, service-logo, calendar and user-content colours are not part of the
brand and are not converted to gray. Liquid Glass, navigation, recording,
transcription, summaries, Ask AI and the widget layouts are unchanged.

## Source of record

- Figma file `EoiMnxa7Htd1wSWobEjYCP`: master `49:13`, black `49:5`,
  white `49:9`, app icon dark `49:68`, app icon light `49:80`.
- `docs/brand/memora-brand-v1/` and `docs/brand/memora-brand-v22/` remain
  historical review packs. Their four-colour artwork is not bundled in the app.
- `tools/checks/test_sidebar_brand_assets.py` guards the production symbol,
  launch assets, app icon and neutral palette.
- `tools/checks/test_brand_lab_assets.py` guards the DEBUG Design Lab and its
  comparison assets.

## Geometry

The symbol is a 428×160 artboard:

| Piece | Geometry |
|---|---|
| Circle | centre `80,80`, radius `80` |
| Upper bar | `x 183`, `y 0`, `210 × 68` |
| Lower bar | `x 183`, `y 92`, `245 × 68` |

The 23-point circle-to-bar gap and the 24-point gap between bars are part of the
geometry and are never normalised. The bars keep their different lengths. There
is no gradient, shadow, outline, rotation, rounding or per-piece colour.

`MemoraSymbol` draws the geometry once with `Canvas`; screens never redraw or
recolour individual pieces. It offers `.automatic` (black in light, white in
dark), `.black` and `.white`. `MemoraBrandTokens` holds the 428:160 ratio, the
24pt minimum, 28pt inline size, 104pt Ask AI empty-state size, 140pt launch size
and 76% app-icon occupancy. Layout padding owns the surrounding air; the pack
does not define a separate clear-space value.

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
| Sidebar header, top left | Wordmark alone, 96pt wide |
| Ask AI empty state | Symbol alone, 104pt wide, faint |
| Ask AI thinking row | Symbol at the 28pt inline size; static by default |
| Ask AI settled answer | Symbol at the 28pt inline size on the actions row |
| Ask AI share card | Wordmark alone on a neutral card |
| Launch screen and first frame | Symbol alone, 140pt wide, centred |
| Home screen | Black 1024×1024 app icon with the white 76% symbol |
| Project list rows | Compact cover from eight monochrome geometric compositions |
| Today / Ask AI / Project widgets | Template monochrome mark on the neutral container |

The wordmark and symbol are not shown together. The sidebar is `memora`, not the
symbol; Ask AI uses only the symbol. The Ask AI header does not repeat the app
name. Interface glyphs remain Lucide; provider logos keep their official
colours.

## Launch

`Project.json` sets `UILaunchScreen.UIImageName` to `MemoraSymbol` and its
background to `MemoraLaunchBackground` (`#F8F8F8` light, `#212121` dark).
`MemoraLaunchView` continues the same symbol on the same background for the
first frame and fades out in 0.32s. It never waits on a timer, does not receive
touches, and disappears at once under Reduce Motion.

## App icon

`AppIcon.appiconset` uses a 1024×1024 opaque black field with the white symbol
at 76% width, for both appearances. iOS applies the mask; no corner radius is
baked in. The white-field / black-symbol study and 70% / 82% occupancy studies
stay in the DEBUG Design Lab and are not production inputs.

## Motion

Production uses the exact static symbol. `MemoraThinkingIndicator` offers
`.still` and a quiet `.pulse` that only changes opacity; `.still` is the
production default. The old four-piece Assembly and the old motion atlas are
removed. `MemoraBrandMonochromeMotion` is a DEBUG-only comparison of Origin,
Accumulation, Retrieval and Synthesis; it is not wired into a production state.
Reduce Motion suppresses visual movement but never delays recording, saving,
search or the arrival of answer text.

## Brand Design Lab

Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
ブランド・デザインラボ（Monochrome 1.0） keeps the review record: the exact
symbol at production sizes, the app-icon studies, the Paper and Monochrome
palettes, typography, the eight covers, the DEBUG motion candidates, the eight
review gates and the 30-item decision register. It writes no setting and offers
no apply action. The production contract is this document, `DESIGN.md` and the
two brand checks below; earlier monochrome research lives in Git history.

## Verification

```sh
python3 -B tools/checks/test_sidebar_brand_assets.py
python3 -B tools/checks/test_brand_lab_assets.py
python3 -B tools/checks/test_design_tokens.py
bitrig build -destination 'generic/platform=iOS Simulator'
bitrig preview -platform iOS
```

Inspect the launch symbol, sidebar wordmark, Ask AI empty state, a settled
answer, the thinking row, the Home tab bar and the home-screen icon in both
appearances. Compilation alone is not visual validation; the simulator does not
prove Liquid Glass rendering, real-device masking, VoiceOver order or
performance.
