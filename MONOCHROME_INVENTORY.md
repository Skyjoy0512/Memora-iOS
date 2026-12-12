# Monochrome Brand Inventory

Baseline `79d389b7`; work branch `design/monochrome-identity`.
Status after Phase 12 implementation.

## Symbol and brand components

| Area | Final implementation |
|---|---|
| `App/MemoraSymbol.swift` | Native `Canvas` mark: circle (80,80,r80) and bars (183,0,210,68), (183,92,245,68) in a 428×160 space; `.automatic`, `.black`, `.white` |
| `App/MemoraBrandTokens.swift` | 428:160, 24pt minimum, 28pt inline, 104pt Ask AI empty state, 140pt launch, 76% icon |
| `App/MemoraBrandAssemblyMark.swift` | Removed |
| `App/MemoraThinkingIndicator.swift` | Static production mark; optional opacity pulse; legacy A–C geometry removed |
| `App/AIResponseActionBar.swift` | Inline 28pt symbol |
| `App/AgentPromptSuggestionsView.swift` | Static 104pt symbol at 26% opacity |
| `App/MemoraLaunchView.swift` | 140pt symbol over `MemoraPalette.background` |
| `App/MemoraWordmark.swift` | Supplied outlined lower-case wordmark, template ink; letterforms unchanged |
| `App/OnboardingView.swift` | Wordmark and neutral surfaces; no symbol redraw |

## Colour and surfaces

| Area | Final implementation |
|---|---|
| `App/MemoraPalette.swift` | Neutral semantic palette `#F8F8F8` / `#212121`, white / `#2C2C2C` surfaces, near-black / white ink; functional danger, warning, success retained |
| `App/MemoraBrandColor.swift` | Black, white and dynamic primary only |
| `Assets.xcassets/AccentColor.colorset` | Black light / white dark |
| `MemoraLaunchBackground.colorset` | `#F8F8F8` / `#212121` |
| `BrandLabCatalog` | Paper and Monochrome palettes, 30 decisions, 8 gates |
| `Widget Extension/MemoraWidgetBrand.swift` | Neutral container and template monochrome mark |

## Icons and graphics

| Area | Final implementation |
|---|---|
| `AppIcon.appiconset` | 1024×1024 opaque black field, white symbol at 76%; no baked-in radius |
| `MemoraCurrentAppIcon.imageset` | Same production icon for the Design Lab |
| `MemoraMonoIcon70/76/82.imageset` | Black-field occupancy studies |
| `MemoraMonoIcon76Light.imageset` | White-field / black-symbol comparison |
| `MemoraMonoCover01…08.imageset` | Eight monochrome geometric covers used by `MemoraProjectCover` |
| `MemoraArtwork01…08.imageset` | Removed |
| `MemoraAssembly*` | Removed |
| `MemoraPlayfulSymbol*` | Removed |
| `MemoraLegacySymbol` | Removed |
| `MemoraIconCandidate60/66/72` | Removed |
| `MemoraWidgetSymbol` | Template 428:160 mark |
| `MemoraSymbol.imageset` | Light/dark launch rasters (160×60 @1x, 320×120 @2x, 480×180 @3x) |

## Motion

| Area | Final implementation |
|---|---|
| Production | Exact static symbol |
| `MemoraThinkingIndicator` | `.still` default; `.pulse` opacity only; Reduce Motion respected |
| `MemoraBrandMonochromeMotion` | DEBUG-only Origin / Accumulation / Retrieval / Synthesis candidates |
| Old `MemoraBrandMotionData` / player / Assembly | Removed |

## Functional exceptions (not monochrome)

- Recording red, destructive/error/warning/success semantic colours.
- System status colours, Apple/Google/service logos, user images, user-selected
  colours, calendar colours and data-series colours.
- Business-document themes and corporate templates are document content, not app
  brand colour.
