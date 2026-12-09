# Brand Design Lab — rollback

## Restore point

- Tag: `backup/pre-brand-lab-2026-12-06`
- Commit: `3ab72c86a98c255fca9824433549ec629754164f`
- Working tree was clean when tagged.

## Revert only the production adoption

The adoption is one normal commit after the lab commits.

```sh
git revert <production-adoption-commit>
git commit -m "Restore the v1 brand mark and icon"
```

Or restore files directly from the v1 record:

- `docs/brand/memora-brand-v1/svg/memora-symbol-black.svg` and
  `memora-symbol-white.svg` → `App/Assets.xcassets/MemoraSymbol.imageset/`
  with the old light/dark `Contents.json`.
- `docs/brand/memora-brand-v1/AppIcon-{light,dark}-1024.png` →
  `App/Assets.xcassets/AppIcon.appiconset/memora-appicon-{light,dark}.png`.
- Restore `MemoraBrandTokens` to 147×71, inline 30, empty state 103, 70% icon
  occupancy, and the old clear-space values; remove `MemoraLegacyBrandTokens`
  or leave it unused only after checking.
- Remove the adoption labels from the lab and restore the pre-adoption
  documentation if the history should read as pre-adoption.

The old symbol and icon never leave the repository: they are kept in
`docs/brand/memora-brand-v1/` and `MemoraCurrentAppIcon.imageset`.

## Revert the lab and the adoption together

```sh
git revert --no-commit <first-brand-lab-commit>^..<production-adoption-commit>
git commit -m "Revert the brand design lab and adoption"
```

## Return the branch to the baseline

The brand was also fast-forwarded into `main` and pushed to Bitrig and GitHub on
2026-12-06, so resetting this branch no longer undoes the adoption. To undo it
on `main`, use the revert commits above on `main` and push normally; never
rewrite published `main`.

```sh
git switch brand/design-lab-v22
git reset --hard backup/pre-brand-lab-2026-12-06
```

Use the hard reset only on this branch, and only after confirming no other work
lives on it. Never force-push `origin`.

## Files added by the lab

- `docs/brand/memora-brand-v22/`
- `docs/development/brand-lab/`
- `App/Assets.xcassets/MemoraPlayfulSymbol.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolInk.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolIvory.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate60.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate66.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate72.imageset/`
- `App/Assets.xcassets/MemoraCurrentAppIcon.imageset/`
- `App/Assets.xcassets/MemoraArtwork01…08.imageset/`
- `App/BrandLabCatalog.swift`
- `App/BrandLabArtworkSection.swift`
- `App/MemoraProjectCover.swift`
- `App/MemoraBrandAssemblyMark.swift`
- `App/Assets.xcassets/MemoraAssembly{Block,Fragment,Peak,Orb}.imageset/`
- `App/MemoraBrandMotionData.swift`, `App/MemoraBrandMotionPlayer.swift`
- `docs/brand/memora-brand-v22/motion/motion-reference.json`
- `Widget Extension/MemoraWidgetBrand.swift`
- `Widget Extension/Assets.xcassets/`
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
- `tools/checks/test_brand_lab_assets.py`
- `BRAND_IMPLEMENTATION_PLAN.md`, `BRAND_PROGRESS.md`, `BRAND_CHANGELOG.md`,
  `BRAND_ROLLBACK.md`, `BRAND_VALIDATION.md`, `BRAND_DECISIONS.md`

## Files changed by the production adoption

- `App/Assets.xcassets/MemoraSymbol.imageset/` (four-colour artwork)
- `App/Assets.xcassets/AppIcon.appiconset/` (66% light/dark)
- `App/Assets.xcassets/MemoraLegacySymbol.imageset/` (old v1 baseline)
- `App/MemoraBrandTokens.swift`, `App/MemoraLegacyBrandTokens.swift`
- `App/MemoraSymbol.swift`, `App/MemoraThinkingIndicator.swift`,
  `App/MemoraThinkingMotionExampleView.swift`
- `App/MemoraPalette.swift`, `App/MemoraBrandColor.swift`,
  `App/Assets.xcassets/MemoraLaunchBackground.colorset/`
- `App/MemoraTypography.swift`, `App/HomeView.swift`,
  `App/JournalSummaryView.swift`, `App/RootTabGlassOverlay.swift`
- `App/ProjectListRow.swift`, `App/ProjectCard.swift` (compact cover)
- `Widget Extension/MemoraTodayWidget.swift`,
  `Widget Extension/MemoraAskAIWidget.swift`,
  `Widget Extension/MemoraProjectWidget.swift` (widget brand)
- `App/BrandLab*` labels and tests
- `docs/BRANDING.md`, `tools/checks/test_sidebar_brand_assets.py`,
  `tools/checks/test_brand_lab_assets.py`
- `App/StateGalleryView.swift` (DEBUG-only navigation row)

## Production safety

The adopted visual changes are the symbol, its inline sizes, the launch asset,
the AppIcon, the Paper palette and the journal serif (plus the warm lens tint).
The wordmark, functional sans, tab bar behavior, recording, Live Activity and
all data/store code are untouched. The lab code remains
`#if DEBUG`; the comparison imagesets are still bundled but unreferenced in
Release.
