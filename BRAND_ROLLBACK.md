# Brand Design Lab — rollback

## Restore point

- Tag: `backup/pre-brand-lab-2026-12-06`
- Commit: `3ab72c86a98c255fca9824433549ec629754164f`
- Working tree was clean when tagged.

## Revert only this work (keep later commits)

```sh
git revert --no-commit <first-brand-lab-commit>^..<last-brand-lab-commit>
git commit -m "Revert the brand design lab"
```

## Return the branch to the baseline

```sh
git switch brand/design-lab-v22
git reset --hard backup/pre-brand-lab-2026-12-06
```

Use the hard reset only on this branch, and only after confirming no other work
lives on it. Never force-push `origin`.

## Files this work adds

- `docs/brand/memora-brand-v22/`
- `docs/development/brand-lab/`
- `App/Assets.xcassets/MemoraPlayfulSymbol.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolInk.imageset/`
- `App/Assets.xcassets/MemoraPlayfulSymbolIvory.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate60.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate66.imageset/`
- `App/Assets.xcassets/MemoraIconCandidate72.imageset/`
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
- `tools/checks/test_brand_lab_assets.py`
- `BRAND_IMPLEMENTATION_PLAN.md`, `BRAND_PROGRESS.md`, `BRAND_CHANGELOG.md`,
  `BRAND_ROLLBACK.md`, `BRAND_VALIDATION.md`, `BRAND_DECISIONS.md`

## Files this work edits

- `App/StateGalleryView.swift` (one DEBUG navigation row)

No production asset, token, icon, palette, font, recording, Live Activity or
assistant file is edited. Removing the files above and the gallery row restores
the baseline UI exactly.

## Production safety

The lab is compiled only in Debug. Release builds contain neither the lab
views nor their asset lookups (the imagesets are still bundled but unreferenced;
removing them is part of the rollback above). The approved v1 AppIcon and
`MemoraPalette` are untouched.
