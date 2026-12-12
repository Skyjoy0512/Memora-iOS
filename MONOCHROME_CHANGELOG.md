# Monochrome Changelog

## 2026-12-12

- Created restore point `backup/pre-monochrome-brand` / tag
  `pre-monochrome-brand-20261212` at `79d389b7`.
- Created work branch `design/monochrome-identity`.
- Recorded baseline build success and Home screenshot.
- Recorded the Figma master symbol and app-icon geometry.
- Started the inventory and implementation plan (`e0366e77`).
- Replaced `MemoraSymbol` with the native 428:160 circle-and-bars mark.
  `MemoraBrandTokens` now uses 28pt inline, 104pt Ask AI empty state, 140pt
  launch and 76% icon occupancy. Regenerated the light/dark launch asset.
  `MemoraPalette`, `MemoraBrandColor`, `AccentColor` and
  `MemoraLaunchBackground` moved to neutral values. Ask AI, the thinking row,
  the share card, tasks and deleted items follow the new palette. Commit
  `ed580eb4`.
- Generated the 1024×1024 black-field / white-symbol app icon at 76%, the
  inverted comparison and 70/82% studies. Commit `78eaa28c`.
- Replaced the eight project covers with monochrome geometric compositions and
  wired them to the stable project UUID. Commit `12fb5f94`.
- Updated the DEBUG Design Lab for Monochrome 1.0: symbol, icon, palette,
  covers, motion candidates and register copy. Commit `4bf69707`.
- Migrated the widget mark to a template of the same geometry, removed the old
  four-colour bundle and updated the brand checks. Commit `b706a0a4`.
- Updated `docs/BRANDING.md` and the monochrome management documents.
- Recorded simulator screenshots for Home, Library and Ask AI.
