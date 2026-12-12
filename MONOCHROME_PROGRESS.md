# Monochrome Progress

Branch: `design/monochrome-identity`
Baseline: `79d389b7` (`backup/pre-monochrome-brand`, tag `pre-monochrome-brand-20261212`)

| Phase | Status | Evidence |
|---|---|---|
| 0. Restore point and baseline | Done | Backup branch/tag, baseline build, `docs/development/monochrome-brand/baseline/home-before.png` |
| 1. Inventory and plan | Done | `MONOCHROME_INVENTORY.md`, `MONOCHROME_IMPLEMENTATION_PLAN.md`, commit `e0366e77` |
| 2. Symbol and tokens | Done | `MemoraSymbol`, `MemoraBrandTokens`, launch asset; commit `ed580eb4` |
| 3. Neutral palette and accent | Done | `MemoraPalette`, `MemoraBrandColor`, `AccentColor`, launch background; commit `ed580eb4` |
| 4. Product UI surfaces | Done | Ask AI, Home/Library chrome, tasks, deleted items, share card; commit `ed580eb4` |
| 5. Launch and onboarding | Done | New launch symbol and neutral canvas; wordmark template unchanged; commit `ed580eb4` |
| 6. App icon | Done | Black field / white 76% symbol, inverted and 70/82% studies; commit `78eaa28c` |
| 7. Motion | Done | Static production mark, still/pulse thinking indicator, DEBUG candidates; commits `ed580eb4`, `4bf69707` |
| 8. Covers and graphics | Done | Eight monochrome covers wired to the stable project UUID; commit `12fb5f94` |
| 9. Design Lab | Done | Monochrome 1.0 sections, palette comparison, register copy; commit `4bf69707` |
| 10. Widgets and extensions | Done | Template widget mark, neutral widget background; commit `b706a0a4` |
| 11. Old-brand audit | Done | Old four-colour assets, Assembly, legacy motion and icon studies removed; checks updated; commit `b706a0a4` |
| 12. Verification | Done | Build and brand checks pass; Home/Library/Ask AI screenshots and documentation recorded |

## Verification snapshot

- iOS Simulator build: passed after the symbol, icon, cover, lab, widget and
  old-asset changes.
- `python3 -B tools/checks/test_sidebar_brand_assets.py`: 9 tests passed.
- `python3 -B tools/checks/test_brand_lab_assets.py`: 8 tests passed.
- `python3 -B tools/checks/test_design_tokens.py`: 5 tests passed after updating
  the stale navigation and cover expectations.
- `run-optimization-checks.py`: blocked by a pre-existing `LibraryView.swift`
  `fileSections` mismatch in `run-performance-checks.py`; unrelated to this
  migration.
- Screenshots: `docs/development/monochrome-brand/` (baseline Home, Home after,
  Library after, Ask AI after).

## Open items

- Real-device icon mask and Liquid Glass rendering.
- Fresh-install launch-screen capture on a clean simulator (the first launch
  after install can show SpringBoard's cached snapshot from the previous build).
- VoiceOver order, large Dynamic Type and Reduce Transparency on device.
- Performance of the `Canvas` symbol at launch and in lists.
- Final merge to `main` and publication are intentionally not done.
