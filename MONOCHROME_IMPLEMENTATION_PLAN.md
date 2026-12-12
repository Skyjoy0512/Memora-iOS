# Memora Monochrome Brand Migration Plan

## Restore points

- Baseline commit: `79d389b7023e83c326bbdd57db9e302af1b01145` (`79d389b7`)
- Backup branch: `backup/pre-monochrome-brand`
- Backup tag: `pre-monochrome-brand-20261212`
- Work branch: `design/monochrome-identity`
- Baseline build: iOS Simulator build succeeded before changes.
- Baseline screenshot: `docs/development/monochrome-brand/baseline/home-before.png`

## Source of truth

Figma file `EoiMnxa7Htd1wSWobEjYCP`:
- Symbol master `49:13`, black `49:5`, white `49:9`
- App icon dark `49:68`, light `49:80`
- Geometry: 428×160, circle (80,80,r80), upper rect (183,0,210,68), lower rect (183,92,245,68)
- App-icon symbol occupancy: 76%, no baked-in corner radius

## Phases

1. **Phase 0 — protect current HEAD.** Done: baseline commit, backup branch/tag,
   work branch, baseline build and Home screenshot.
2. **Phase 1 — inventory.** Done: `MONOCHROME_INVENTORY.md`; commit `e0366e77`.
3. **Phase 2 — native symbol and tokens.** Done: `MemoraSymbol` draws the exact
   geometry; `MemoraBrandTokens` holds 428:160, 28pt inline, 104pt Ask AI empty
   state, 140pt launch and 76% icon; launch asset regenerated. Commit
   `ed580eb4`.
4. **Phase 3 — neutral palette and accent.** Done: `MemoraPalette`,
   `MemoraBrandColor`, `AccentColor` and `MemoraLaunchBackground` use neutral
   values; functional status colours remain. Commit `ed580eb4`.
5. **Phase 4 — product UI surfaces.** Done: Ask AI empty state and inline mark,
   thinking row, share card, Home/Library chrome, tasks and deleted items.
   Commit `ed580eb4`.
6. **Phase 5 — launch, onboarding and wordmark.** Done: launch view uses the
   same 140pt mark and neutral canvas; the wordmark template and letterforms are
   unchanged. Commit `ed580eb4`.
7. **Phase 6 — app icon.** Done: 1024×1024 black field with the white 76%
   symbol; inverted and 70/82% studies are DEBUG-only. Commit `78eaa28c`.
8. **Phase 7 — motion.** Done: production stays static; `MemoraThinkingIndicator`
   is still by default with an optional opacity pulse; old Assembly and atlas
   removed; DEBUG `MemoraBrandMonochromeMotion` compares Origin, Accumulation,
   Retrieval and Synthesis. Commits `ed580eb4`, `4bf69707`.
9. **Phase 8 — covers and graphics.** Done: eight fixed monochrome compositions
   selected by the stable project UUID. Commit `12fb5f94`.
10. **Phase 9 — Design Lab.** Done: Monochrome 1.0 symbol, icon, palette, cover,
    motion and register sections. Commit `4bf69707`.
11. **Phase 10 — widgets and extensions.** Done: widget mark is a template of the
    428:160 geometry; widget background is neutral. Commit `b706a0a4`.
12. **Phase 11 — old-brand audit.** Done: old four-colour covers, Assembly
    pieces, symbol variants, icon studies and DEBUG atlas removed from the
    bundle; brand checks updated. Commit `b706a0a4`.
13. **Phase 12 — verification.** Build, brand checks and simulator screenshots
    recorded. Remaining unverified items are listed in
    `MONOCHROME_VALIDATION.md`.

## Constraints

- Do not change navigation, recording, transcription, summaries, AI, RAG, database, authentication, billing, Bundle ID, App Group or Keychain.
- Do not merge to main or publish.
- Keep every phase in an independent commit.
- Do not claim real-device, Liquid Glass, accessibility or performance validation
  from compilation alone.
