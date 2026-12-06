# Brand Design Lab — progress

Updated 2026-12-06.

## Current

- Phase: 4 — Verification complete
- Task: final review handoff
- Next: the person reviews the lab and decides each gate; no candidate is
  applied until then

## Completed

- Baseline restore point: tag `backup/pre-brand-lab-2026-12-06` at
  `3ab72c86a98c255fca9824433549ec629754164f`.
- Branch `brand/design-lab-v22`.
- v2.2 pack reviewed; selected files copied to `docs/brand/memora-brand-v22/`
  (no `archive/`, no prototype HTML).
- Persistent state files created.
- `MemoraPlayfulSymbol` imageset from `color.svg`; `MemoraPlayfulSymbolInk`
  and `MemoraPlayfulSymbolIvory` from the supplied monochrome variants. Only
  root `width`/`height` attributes were added; paths are unchanged.
- `MemoraIconCandidate60/66/72` imagesets from the supplied light/dark 1024
  PNGs; `MemoraCurrentAppIcon` from the approved v1 icons.
- `BrandLabCatalog`, the six lab sections and the read-only 30-item decision
  register implemented behind `#if DEBUG`.
- Gallery link added under 状態と復旧UIを確認.
- `tools/checks/test_brand_lab_assets.py` added (8 tests, OK).
- Debug and Release simulator builds succeeded; preview launched.
- Light/dark, XXL and filter captures recorded under
  `docs/development/brand-lab/`.

## Not started (needs the person)

- Approving or rejecting any decision ID.
- Real-device icon mask, Liquid Glass, font, motion-cost and VoiceOver checks.
- AppIcon, palette, typography, launch screen or production migration.
- Recording / Live Activity changes (held).
- Publication.

## Current files

- `docs/brand/memora-brand-v22/` (source pack subset)
- `docs/development/brand-lab/` (11 review captures and their README)
- `App/Assets.xcassets/MemoraPlayfulSymbol.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolInk.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolIvory.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate{60,66,72}.imageset/`
- `App/Assets.xcassets/MemoraCurrentAppIcon.imageset/`
- `App/BrandLabCatalog.swift`
- `App/BrandLabView.swift`
- `App/BrandLabSymbolSection.swift`
- `App/BrandLabIconSection.swift`
- `App/BrandLabPaletteSection.swift`
- `App/BrandLabTypeSection.swift`
- `App/BrandLabMotionSection.swift`
- `App/BrandLabReviewSection.swift`
- `App/BrandLabDecisionRegisterView.swift`
- `App/BrandLabSection.swift`
- `App/BrandLabStatusPill.swift`
- `App/StateGalleryView.swift` (one DEBUG navigation row)
- `tools/checks/test_brand_lab_assets.py`
- `BRAND_*.md`

## Latest commit

- `ba0a166f` — Add the review-only brand design lab (implementation, assets,
  screenshots and validation).
- Baseline: `3ab72c86` (`backup/pre-brand-lab-2026-12-06`).

## Build / test

- Debug: succeeded (12 pre-existing warnings, none from the lab).
- Release: succeeded (same 12 warnings).
- `test_brand_lab_assets.py`: 8 tests, OK.
- `test_sidebar_brand_assets.py`: 7 tests, OK.
- `test_design_tokens.py`: 5 tests, OK.
- `check-motion-policy.py`: passed.
- `bitrig test`: no test targets in this Project.json project.

## Open errors

- None.

## Restore point

- `git switch -c restore/brand-lab backup/pre-brand-lab-2026-12-06` for a
  clean comparison, or follow `BRAND_ROLLBACK.md`.
