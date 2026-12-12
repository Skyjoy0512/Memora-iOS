# Monochrome Brand Inventory

Baseline `79d389b7`; work branch `design/monochrome-identity`.

## Symbol and brand components

| Area | Current implementation | Action |
|---|---|---|
| `App/MemoraSymbol.swift` | Four-colour `MemoraSymbol` image asset, 100×96 | Replace with native 428×160 circle + two rectangles |
| `App/MemoraBrandTokens.swift` | 100×96 metrics, 72pt empty state, 26pt inline, 66% icon | Replace with 428:160 metrics and optical sizes |
| `App/MemoraBrandAssemblyMark.swift` | Four-piece coloured Assembly animation | Replace production usage with static monochrome mark; keep lab comparison only if useful |
| `App/MemoraThinkingIndicator.swift` | Coloured symbol, legacy v1 arcs, pulse | New monochrome symbol; keep still + subtle pulse; remove legacy production geometry |
| `App/AIResponseActionBar.swift` | Inline `MemoraSymbol` 26pt | Keep call site; adapt to horizontal ratio |
| `App/AgentPromptSuggestionsView.swift` | Assembly mark at Ask AI empty state | Use static monochrome symbol at 96–128pt |
| `App/MemoraLaunchView.swift` | Symbol over Paper background | Symbol over neutral background |
| `App/MemoraWordmark.swift` | Template wordmark | Keep letterforms; monochrome ink only |
| `App/OnboardingView.swift` | Wordmark | Keep; verify ink |

## Colour and surfaces

| Area | Current implementation | Action |
|---|---|---|
| `App/MemoraPalette.swift` | Warm Paper palette; focus blue | Neutral light/dark semantic mapping |
| `App/MemoraBrandColor.swift` | #111 ink, warm neutral | Brand black/white and neutral primary |
| `Assets.xcassets/AccentColor.colorset` | Blue | Neutral black/white |
| `MemoraLaunchBackground.colorset` | Warm off-white / warm near-black | #F8F8F8 / #212121 |
| `BrandLabCatalog` | Paper and old v1 swatches | Monochrome comparison and contrast checks |
| `App/MemoraWidgetBrand.swift` | Paper surfaces, four-colour mark | Neutral surfaces, template monochrome mark |

## Icons and graphics

| Area | Current implementation | Action |
|---|---|---|
| `AppIcon.appiconset` | Light/dark brand icon | Regenerate from exact 428:160 symbol, black/white backgrounds |
| `MemoraArtwork01…08` | Four-colour A01 compositions | Replace with monochrome geometric compositions used by `MemoraProjectCover` |
| `MemoraAssemblyBlock/Fragment/Peak/Orb` | Four-colour pieces | Not production; keep only DEBUG comparison or remove after audit |
| `MemoraPlayfulSymbol*` | Four-colour symbol variants | Not production; keep for rollback/lab comparison |
| `MemoraWidgetSymbol` | Four-colour widget copy | Replace with template monochrome symbol |
| `MemoraSymbol.imageset` | Four-colour launch image | Replace with light/dark launch variants |
| `MemoraCurrentAppIcon` / candidate imagesets | Brand-lab icon comparisons | Update or remove from production display |

## Motion

| Area | Current implementation | Action |
|---|---|---|
| `MemoraBrandAssemblyMark` | 780ms four-piece assembly | Do not apply to new symbol; production static |
| `MemoraThinkingIndicator` | Still + legacy A/B/C + pulse | Still + pulse; new geometry |
| `MemoraBrandMotionData` / player | DEBUG four-colour atlas | Monochrome colour data; retain comparison only in lab |
| `BrandLabMotionSection` | Four-colour motion atlas | Update labels and ink; no production animation |

## Functional exceptions (do not monochrome)

- Recording red, destructive/error/warning/success semantic colors.
- System status colors, Apple/Google/service logos, user images, user-selected colors, data-series colors.
