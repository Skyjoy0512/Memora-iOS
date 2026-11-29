# Memora brand (v1)

The approved source is `Memora-Brand-Assets-v1.zip`, supplied on 2026-11-28.
It replaces the earlier geometric v3 mark, the old sidebar lettering and the
old app icon. The supplied SVGs are the design of record: no screen redraws,
retints or re-proportions the symbol. The wordmark stays the supplied
outlined lower-case `memora`; it is never rebuilt with SwiftUI `Text`.

## Source of record

The supplied files are kept byte for byte in `docs/brand/memora-brand-v1/`:

- `svg/memora-symbol-{black,white,currentColor}.svg` — the symbol at 147×71.
- `svg/memora-wordmark-{black,white}.svg` — the outlined wordmark.
- `svg/memora-{horizontal,stacked}*.svg` — supplied lockups for other media.
- `AppIcon-{light,dark}*.{svg,png}` — the 1024×1024 app icons.
- `README.md`, `guidelines/` — the supplied measurement and usage notes.

`tools/checks/test_sidebar_brand_assets.py` guards the hashes of the supplied
files that the app bundles, so an accidental redraw fails the check.

## Geometry

The open arc and the closed circle share one radius. The vertical legs of the
arc are 32 long, the stroke is 7, the gap between the two shapes is 5, and the
ink bounds are 147×71. Clear space is measured from the ink: 16 at the
minimum and 32 at the standard, both proportional to the displayed width.

`MemoraBrandTokens` holds these values. The Ask AI page uses two sizes from
those tokens: the 147pt hero symbol (the same size as the launch screen) and
one 30pt inline symbol shared by the thinking row and the answer actions, so
no Ask AI mark is sized ad hoc. `MemoraSymbol` keeps the 147:71 aspect ratio,
offers the proportional clear-space options, and draws the light or dark
artwork from `MemoraSymbol.imageset`. `MemoraWordmark` draws the supplied
outlined SVG through `MemoraWordmark.imageset` as a template so the sidebar can
use brand ink in either appearance and the share card can force black.

## Placement

| Place | Artwork |
|---|---|
| Sidebar header, top left | Wordmark alone, 96pt wide, aligned to the menu icons |
| Ask AI empty state | Symbol alone, 103pt wide (30% below the launch size), faint and static |
| Ask AI thinking row | Symbol alone at the one 30pt inline size |
| Ask AI settled answer | Symbol alone at the same 30pt inline size, on the actions row |
| Ask AI share card | Wordmark alone on the white card |
| Launch screen and first frame | Symbol alone, centred |
| Home screen | Supplied light and dark app icons |

The wordmark and symbol are not shown together. The sidebar is `memora`, not
the symbol; Ask AI uses only the symbol. The Ask AI header does not repeat the
app name: search is a 44pt glass control immediately left of history, the same
as the other header buttons. A person scope keeps the person's name in the
search control's accessibility label, not a wide title. Interface glyphs,
provider logos and unrelated artwork are unchanged.

## Launch

`Project.json` sets `UILaunchScreen.UIImageName` to `MemoraSymbol` and its
background to `MemoraLaunchBackground` (white in light, `#212121` in dark, the
same as the app canvas). `MemoraLaunchView` continues the same symbol on the
same background for the first frame and fades out in 0.32s. It never waits on
a timer, does not receive touches, and disappears at once under Reduce Motion.
The launch screen does not delay model loading or pending work.

## App icon

`AppIcon.appiconset` uses the supplied light and dark 1024×1024 RGB images.
The symbol occupies 70% of the icon and has no baked-in rounding; iOS applies
the mask. The supplied pack has no tinted artwork, so the set omits a tinted
slot and lets iOS derive the tinted appearance from the light icon instead of
keeping the old mark. The icon is not redrawn in Swift.

## Thinking animation

`MemoraThinkingIndicator` holds the candidates. Production currently uses
`.still`: the real status line continues to carry the state, and the symbol
itself does not animate until a candidate is approved.

The comparison screen is Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
ブランドのモーション（比較） (`MemoraThinkingMotionExampleView`, DEBUG only).
Each candidate can be stopped independently, and Reduce Motion turns all of
them into the static symbol.

- **A — Formation.** The right-hand arc starts open at the bottom and closes
  into the circle along the same radius.
- **B — Resonance.** The arc and circle respond with a small opacity and scale
  pulse, offset in time.
- **C — Continuity.** The arc's legs extend and contract while the circle's
  stroke opens and closes, preserving the shared curvature.
- **D — Subtle Pulse.** The supplied artwork keeps its exact shape; only its
  opacity changes.

All candidates use a fixed 147:71 frame, no rotation, no gradient or glow and
no layout change. The vector candidates are sampled from the same geometry;
candidate D uses the supplied image. The animation pauses off screen and under
Reduce Motion, and the production row is removed on completion, cancellation
or failure so nothing keeps running.

## Cleanup

`memora-sidebar-wordmark.imageset`, `MemoraBrandMark`, `MemoraBrandShape`,
`MemoraBrandGeometry`, `MemoraBrandLockup`, `MemoraThinkingLogo` and the
earlier v3 artwork under `docs/brand/memora-geometric-v3/` are removed after
their last reference was switched. Bundle identifiers, signing, the app name,
navigation, data, models and processing are unchanged.

## Verification

Run `python3 -B tools/checks/test_sidebar_brand_assets.py`, then
`bitrig preview -platform iOS`; inspect the sidebar, Ask AI empty state, a
settled answer and the thinking row in both appearances. The motion screen is
visual validation of the candidates only; it is not an adopted animation.
Compilation alone is not visual validation.
