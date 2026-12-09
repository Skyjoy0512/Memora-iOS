# Memora brand

Current production identity: **Playful Assembly**, adopted 2026-12-06 from the
supplied Memora Brand Master v2.2. The supplied artwork is the design of record:
no screen redraws, retints or re-proportions the symbol. The wordmark stays the
supplied outlined lower-case `memora` from v1 and is never rebuilt with
SwiftUI `Text`.

The app canvas is the Paper palette: `#FCFBF8` / `#191917`, with `#F5F2EB` /
`#232320` surfaces and warm ink. Functional UI, Ask AI and minutes stay on the
system sans; journal headings and body use the system serif as a stand-in for
the unbundled Newsreader / Noto Serif JP. Brand motion scenes remain a comparison candidate in the DEBUG Brand Design Lab;
the compact project cover is adopted. Recording and Live
Activity are unchanged.

## Source of record

- `docs/brand/memora-brand-v1/` — the previous v1 symbol, app icons and
  wordmark, kept byte for byte as history.
- `docs/brand/memora-brand-v22/` — the supplied v2.2 review subset: decisions,
  tokens, gates, four-colour and monochrome symbols, icon studies, artwork,
  motion spec and manifest. `archive/` and prototype HTML are not imported.

`tools/checks/test_sidebar_brand_assets.py` guards the adopted artwork and the
wordmark; `tools/checks/test_brand_lab_assets.py` guards the review assets and
the DEBUG-only lab.

## Geometry

The adopted symbol is four paths in a 100×96 viewBox:

| Piece | Colour |
|---|---|
| block | `#416DA5` |
| fragment | `#668D67` |
| peak | `#D8AC45` |
| orb | `#C76B51` |

`MemoraBrandTokens` holds the 100×96 proportion, 26pt inline size, 72pt Ask AI
empty-state size and 66% app-icon occupancy. `MemoraPalette` holds the adopted
Paper surfaces, warm status colours and the secondary ink at `#6B685F`, six
values darker than the pack so it keeps 4.5:1 on the warm selection surface. The pack does not define a new
clear-space value, so layout padding owns the surrounding air. `MemoraSymbol`
draws the supplied SVG from `MemoraSymbol.imageset` at the proportional height;
it does not redraw the paths. `MemoraWordmark`
draws the v1 outlined SVG through `MemoraWordmark.imageset` as a template so
the sidebar follows brand ink in either appearance.

The previous v1 geometry (147×71, 32 radius, 7 stroke) lives in
`MemoraLegacyBrandTokens` and only the DEBUG motion comparison reads it.

## Placement

| Place | Artwork |
|---|---|
| Sidebar header, top left | Wordmark alone, 96pt wide, aligned to the menu icons |
| Ask AI empty state | Symbol alone, 72pt wide, faint; Assembly plays once on first appearance, then settles static |
| Ask AI thinking row | Symbol alone at the 26pt inline size |
| Ask AI settled answer | Symbol alone at the same 26pt size, on the actions row |
| Ask AI share card | Wordmark alone on the white card |
| Launch screen and first frame | Symbol alone, 100pt wide, centred |
| Home screen | Adopted 66% light and dark 1024×1024 app icons |
| Project list rows | Compact cover from the eight A01 compositions, selected by a stable project UUID; full compositions remain review art |
| Today / Ask AI / Project widgets | Four-colour mark and Paper container background from a widget-target copy |

Journal headings and body use `MemoraTypography.editorialTitle` /
`editorialBody`; Ask AI, minutes, controls and metadata stay on the system sans.
The wordmark and symbol are not shown together. The sidebar is `memora`, not
the symbol; Ask AI uses only the symbol. The Ask AI header does not repeat the
app name: search is a 44pt glass control immediately left of history, the same
as the other header buttons. A person scope keeps the person's name in the
search control's accessibility label, not a wide title. Interface glyphs,
provider logos and unrelated artwork are unchanged.

## Launch

`Project.json` sets `UILaunchScreen.UIImageName` to `MemoraSymbol` and its
background to `MemoraLaunchBackground` (`#FCFBF8` in light, `#191917` in dark,
the same as the app canvas). `MemoraLaunchView` continues the same symbol on the
same background for the first frame and fades out in 0.32s. It never waits on
a timer, does not receive touches, and disappears at once under Reduce Motion.
The launch screen does not delay model loading or pending work.

## App icon

`AppIcon.appiconset` uses the supplied 66% light and dark 1024×1024 RGB images.
The symbol occupies 66% of the icon and has no baked-in rounding; iOS applies
the mask. 60% and 72% remain comparison studies in the DEBUG lab. The previous
v1 icon is retained only for the lab baseline, not for production.

## Thinking animation

`MemoraThinkingIndicator` production uses `.still`: the real status line carries
the state and the adopted symbol does not animate. The previous v1 A–C motion
candidates remain in the DEBUG comparison for history; D pulses the adopted
symbol. None of them is a production animation.

The four Motion Atlas scenes (Assembly, Retrieval, Synthesis, Recomposition)
are playable in the DEBUG brand lab from the reviewed 96-point contours and
keyframes. Production adopts Assembly once at the Ask AI empty state and
Retrieval as a 180ms highlight on the first answer source row; the thinking row
stays static and Reduce Motion skips both highlights.

The comparison screen is Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
ブランドのモーション（比較） (`MemoraThinkingMotionExampleView`, DEBUG only).
Each candidate can be stopped independently, and Reduce Motion turns all of
them into the static symbol.

## Brand Design Lab

Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
ブランド・デザインラボ（v2.2比較） keeps the review record: adopted symbol,
old v1 baseline, icon occupancy, Paper palette, serif stand-in, motion timings,
the eight review gates and the 30-item decision register. It writes no setting
and offers no apply action. See `BRAND_VALIDATION.md` and
`docs/development/brand-lab/`.

## Verification

Run:

```sh
python3 -B tools/checks/test_sidebar_brand_assets.py
python3 -B tools/checks/test_brand_lab_assets.py
python3 -B tools/checks/test_design_tokens.py
python3 -B tools/checks/check-motion-policy.py
bitrig preview -platform iOS
```

Inspect the launch symbol, sidebar wordmark, Ask AI empty state, a settled
answer and the thinking row in both appearances, plus the home-screen icon.
The lab is visual evidence for candidates only; it is not an adopted palette,
type or motion. Compilation alone is not visual validation.
