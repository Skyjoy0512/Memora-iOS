# Monochrome Validation

Baseline `79d389b7`; final implementation on `design/monochrome-identity`.

## Source and geometry

- Figma master `49:13`, black `49:5`, white `49:9`, app icon dark `49:68`,
  light `49:80`: read successfully.
- Symbol geometry confirmed: 428×160, circle (80,80,r80), upper rect
  (183,0,210,68), lower rect (183,92,245,68).
- `MemoraSymbol` is native `Canvas` drawing; no screen embeds a second symbol
  asset.
- Launch, widget and app-icon assets are generated from the same geometry.

## Build

- Baseline iOS Simulator build: passed.
- Post-migration iOS Simulator build: passed after the symbol, palette, icon,
  cover, Design Lab, widget and old-asset removal changes.
- Build command:
  `bitrig build -destination 'generic/platform=iOS Simulator'`.

## Brand checks

| Check | Result |
|---|---|
| `python3 -B tools/checks/test_sidebar_brand_assets.py` | 9 tests passed |
| `python3 -B tools/checks/test_brand_lab_assets.py` | 8 tests passed |
| `python3 -B tools/checks/test_design_tokens.py` | 5 tests passed |
| `python3 -B tools/checks/run-optimization-checks.py` | Blocked before the Swift checks by a pre-existing `LibraryView.swift` `fileSections` mismatch in `run-performance-checks.py`; not caused by this migration |

The design-token test now uses the current Home / Library / Ask AI navigation
and the `MemoraMonoCover` cover names instead of the retired Projects tab and
`MemoraArtwork` covers.

## Contrast

The semantic palette was checked with the WCAG relative-luminance formula:

- `textPrimary`, `textSecondary`, `danger`, `warning` and `success` meet at least
  4.5:1 on `background`, `card`, `selection` and `elevated` in both appearances.
- Control borders use `#808080` where a 3:1 boundary is required.
- Status colours are never the only signal; text, icons or shapes accompany them.

## Screenshots

Directory: `docs/development/monochrome-brand/`

| File | Content |
|---|---|
| `baseline/home-before.png` | Baseline Home with the four-colour mark and Paper palette |
| `home-after.png` | Home with the neutral palette, monochrome tab icons and empty state |
| `library-after.png` | Library with neutral chrome and the monochrome folder empty state |
| `ask-ai-after.png` | Ask AI with the faint 104pt monochrome mark and neutral composer |
| `launch-after.png` | First frame after launch; SpringBoard may show its cached snapshot from the previous build |

## Verified

- Symbol proportions and geometry in source and generated assets.
- Light/dark launch rasters at 1x/2x/3x.
- App icon dimensions, opacity, 76% occupancy studies and inverted comparison.
- Widget template mark and neutral container.
- Eight monochrome covers and their stable-UUID selection.
- No old four-colour asset names or hex codes in production sources.
- Old brand assets and DEBUG motion atlas removed from the bundle.
- Design Lab remains `#if DEBUG` and is not referenced by production code.

## Not verified

- Real-device app-icon mask, home-screen appearance and dark/tinted icon modes.
- Liquid Glass rendering and material compositing on device.
- Fresh-install system launch screen on a clean simulator; the first launch
  after install can show SpringBoard's cached snapshot from the previous build.
- VoiceOver reading order, large Dynamic Type and Reduce Transparency on device.
- Performance of the `Canvas` symbol at launch, in lists and during scrolling.
- Publication, App Store review and any cloud/service behaviour.
