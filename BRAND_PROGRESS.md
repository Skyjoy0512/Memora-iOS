# Brand Design Lab — progress

Updated 2026-12-06.

## Current

- Phase: 6 — Production adoption complete and integrated into `main`
- Task: the adopted brand is on `main` on both Bitrig and GitHub
- Next: the person reviews the remaining comparison candidates; no other
  candidate is applied

## Completed

- Baseline restore point: tag `backup/pre-brand-lab-2026-12-06` at
  `3ab72c86a98c255fca9824433549ec629754164f`.
- Branch `brand/design-lab-v22`, fast-forwarded into `main` on 2026-12-06 and
  pushed to Bitrig `origin/main` and GitHub `github/main` (`311a59f8`).
- v2.2 pack reviewed; selected files copied to `docs/brand/memora-brand-v22/`
  (no `archive/`, no prototype HTML).
- DEBUG Brand Design Lab implemented: symbol, icon, palette, type, motion,
  gates and the 30-item register.
- **Production adoption (2026-12-06):**
  - `MemoraSymbol` now draws the supplied four-colour Playful Assembly SVG.
  - Inline mark is 26pt; Ask AI empty state is 72pt; launch mark is 100pt.
  - `AppIcon.appiconset` uses the supplied 66% light/dark 1024px PNGs.
  - The old v1 mark is kept as `MemoraLegacySymbol` and the v1 geometry as
    `MemoraLegacyBrandTokens` for the DEBUG motion comparison.
  - The lab labels, adoption banner and register note reflect the adoption.
- Guards updated: adopted symbol paths, 66% icon hashes, new tokens, legacy
  geometry and DEBUG-only lab wiring.
- Debug and Release simulator builds succeeded; preview launched.
- Production captures: Ask AI empty state and the 66% icon in Spotlight.
- Lab captures refreshed for the adopted top and icon sections; palette, type
  and motion captures remain from the review phase.
- Bottom tab chrome: a 140pt UIKit-blur frost fades from about 40pt above the
  icon row to the canvas colour, so scrolling text cannot read through the
  tabs. Reduce Transparency uses the canvas gradient. Debug/Release builds and
  the design/motion checks pass (commit `52bb56ad`).
- Paper palette adopted across `MemoraPalette` and the launch background;
  secondary ink `#6B685F` keeps 4.5:1 on the warm selection. The tab lens tint
  is warmed.
- Journal headings and prose use the system serif (`editorialTitle` /
  `editorialBody`); Ask AI, minutes, controls and metadata stay sans.
- The lab shows all eight supplied artworks; the compact cover is adopted in
  production project rows (44×25, stable UUID selection).
- The Motion Atlas gallery player draws the four reviewed scenes from the
  96-point contours and keyframes, with one-shot playback, scrubbing,
  Reduce Motion and scene-phase pausing. Assembly is adopted once at the Ask AI
  empty state; Retrieval is adopted as a 180ms highlight on the first answer
  source row. Synthesis/Recomposition remain gallery-only and production
  thinking stays static.
- The Today, Ask AI and Project widgets now use a four-colour widget copy of
  the adopted mark and the Paper background. Capture and the Live Activity are
  unchanged.

## Not started (needs the person)

- Adopting or rejecting Synthesis and Recomposition for production (the gallery
  player is implemented; Assembly and Retrieval are adopted) or any remaining
  decision ID. Paper, the journal serif and the compact cover are adopted.
- Real-device icon mask, Liquid Glass, font, motion-cost and full VoiceOver
  checks.
- Recording / Live Activity changes (held).
- Publication.

## Current files

- `docs/brand/memora-brand-v22/` (source pack subset)
- `docs/development/brand-lab/` (review and production captures)
- `App/Assets.xcassets/MemoraSymbol.imageset/` (adopted artwork)
- `App/Assets.xcassets/MemoraLegacySymbol.imageset/` (v1 baseline)
- `App/Assets.xcassets/MemoraCurrentAppIcon.imageset/` (v1 baseline)
- `App/Assets.xcassets/MemoraIconCandidate{60,66,72}.imageset/`
- `App/Assets.xcassets/AppIcon.appiconset/` (66% light/dark)
- `App/MemoraBrandTokens.swift`, `App/MemoraLegacyBrandTokens.swift`
- `App/MemoraSymbol.swift`, `App/MemoraThinkingIndicator.swift`
- `App/BrandLab*.swift` (DEBUG only)
- `App/StateGalleryView.swift` (one DEBUG navigation row)
- `tools/checks/test_brand_lab_assets.py`
- `tools/checks/test_sidebar_brand_assets.py`
- `BRAND_*.md`, `docs/BRANDING.md`

## Latest commit

- Baseline: `3ab72c86` (`backup/pre-brand-lab-2026-12-06`).
- Lab: `ba0a166f` and `69b1d263`.
- Production adoption: `562879d9` — Playful Assembly, 26pt inline mark and
  66% app icon.
- Bottom tab frost: `52bb56ad` — 140pt UIKit blur/gradient behind the icon row
  with a Reduce Transparency fallback.
- Paper palette and journal serif: `30f5a747`.
- Artwork comparison gallery: `a563122d`.
- Compact project covers: `9f5287e3`.
- Native brand motion atlas: `54ec2ade`.
- Widget brand: `b2c4eb02`.
- Production Assembly empty state: `2ffbede5`.
- Retrieval source highlight: `70749ec7` — the branch tip before this record
  commit.
- `main`: `311a59f8`, pushed to Bitrig `origin/main` and GitHub `github/main`.

## Build / test

- Debug: succeeded (12 pre-existing warnings, none from the adoption).
- Release: succeeded (same 12 warnings).
- `test_brand_lab_assets.py`: 10 tests, OK.
- `test_sidebar_brand_assets.py`: 7 tests, OK.
- `test_design_tokens.py`: 5 tests, OK.
- `check-motion-policy.py`: passed.
- `bitrig test`: no test targets in this Project.json project.

## Open errors

- None.

## Restore point

- Restore from an existing commit or tag on `main` (for example `git restore --source backup/pre-brand-lab-2026-12-06 -- <path>`); do not create a new branch. Historical note: `git switch -c restore/brand-lab backup/pre-brand-lab-2026-12-06` was for
  pre-lab state, or follow `BRAND_ROLLBACK.md` to revert only the adoption.
