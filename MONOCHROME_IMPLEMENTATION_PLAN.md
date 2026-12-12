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

## Phases

1. Phase 0: protect current HEAD; record build and baseline screenshots.
2. Phase 1: inventory every symbol, palette, icon, launch, widget, lab and motion reference.
3. Phase 2: replace `MemoraSymbol` with the native monochrome 428:160 geometry; keep one source of truth.
4. Phase 3: migrate semantic palette and accent color to neutral values; keep functional status colors.
5. Phase 4: migrate Ask AI, Library/Home, project/folder, settings and shared UI surfaces.
6. Phase 5: launch, authentication/onboarding and wordmark checks.
7. Phase 6: generate monochrome light/dark app icons from the exact geometry.
8. Phase 7: replace old four-piece motion with a static monochrome production state and a DEBUG lab comparison.
9. Phase 8: monochrome geometric default covers and brand graphics.
10. Phase 9: update Design Lab for symbol, palette, icon, typography, controls, glass, states and motion.
11. Phase 10: widget and extension mark migration.
12. Phase 11: audit old four-color codes and old assets; keep functional exceptions.
13. Phase 12: build, host checks, E2E smoke, accessibility and visual review.

## Constraints

- Do not change navigation, recording, transcription, summaries, AI, RAG, database, authentication, billing, Bundle ID, App Group or Keychain.
- Do not merge to main or publish.
- Keep every phase in an independent commit.
