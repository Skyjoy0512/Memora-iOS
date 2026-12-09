# Brand Design Lab — changelog

## 2026-12-06 — `562879d9` production adoption (branch `brand/design-lab-v22`)

The person explicitly asked to apply the reviewed brand. The adopted scope is
the selected direction, the 26pt inline mark and the recommended 66% icon.

### Changed

- `MemoraSymbol` now uses the supplied four-colour Playful Assembly SVG
  (`MemoraSymbol.imageset`) instead of the v1 arc/circle.
- `MemoraBrandTokens`: 100×96 symbol, 26pt inline, 72pt Ask AI empty state,
  66% icon occupancy.
- `AppIcon.appiconset` light/dark replaced with the supplied 66% 1024px PNGs.
- `MemoraThinkingIndicator`: production `.still` uses the adopted symbol; the
  local 26pt thinking row follows. The legacy v1 A–C motion comparison remains
  DEBUG-only and is labelled as history.
- Lab copy, introduction, icon rows, motion link and review gates now reflect
  the adoption; the register carries an adoption note.
- `docs/BRANDING.md` rewritten for the adopted identity; the v1 document set
  remains under `docs/brand/memora-brand-v1/` as history.

### Added

- `MemoraLegacySymbol.imageset` and `MemoraLegacyBrandTokens` for the lab's
  v1 baseline.
- Production captures: Ask AI empty state and the 66% icon in Spotlight.

### Guards

- `test_sidebar_brand_assets.py`: adopted symbol paths, 66% icon hashes, new
  token values and the legacy geometry.
- `test_brand_lab_assets.py`: production token values, adopted AppIcon and the
  retained v1 lab baseline.
- All four design checks pass; Debug and Release builds succeed.

### Paper palette and journal serif (2026-12-06 — `30f5a747`)

- `MemoraPalette` now carries the supplied Paper surfaces, warm ink and status
  colours. Secondary ink is `#6B685F` so it keeps 4.5:1 on the warm selection.
- `MemoraLaunchBackground` follows `#FCFBF8` / `#191917`, matching the canvas.
- Journal headings and prose use `MemoraTypography.editorialTitle` /
  `editorialBody` (system serif). Ask AI, minutes, controls and metadata stay
  on system sans.
- The tab lens tint is warmed slightly to match the Paper surfaces.
- The lab labels the old v1 palette as the comparison baseline and Paper as
  adopted; the serif sample shows the journal role.
- The lab gained an artwork chapter with the eight supplied compositions and a
  compact-cover sample (`a563122d`).
- Project list rows now use a 44×25 compact cover chosen by FNV-1a over the
  project UUID; the eight A01 compositions remain review art. Project cards
  use a 64×36 version.
- The lab gained a native Motion Atlas player for Assembly, Retrieval,
  Synthesis and Recomposition. It uses the reviewed 96-point contours and
  keyframes, one-shot playback, scrubbing and Reduce Motion.
- Production adopts Assembly at the Ask AI empty state: the orb joins the
  existing three pieces once, then settles static. Retrieval is adopted as a
  one-shot 180ms highlight on the first answer source row. Synthesis and
  Recomposition stay gallery-only; Reduce Motion skips both highlights.
- The Today, Ask AI and Project widgets use the adopted four-colour mark and
  Paper background. Capture and the recording Live Activity are untouched.

### Not adopted

- Brand motion scenes, compact covers, recording / Live Activity redesign,
  publication.

## 2026-12-06 — `ba0a166f` (branch `brand/design-lab-v22`)

### Added

- `docs/brand/memora-brand-v22/`: review-only subset of the supplied Brand
  Master v2.2 pack (register, tokens, gates, audit specs, wordmark, symbol and
  icon sources, artwork, motion spec, manifest). Archive and prototype HTML
  excluded.
- `MemoraPlayfulSymbol.imageset`: the supplied four-colour Playful Assembly
  symbol. The bundled SVG adds only root `width`/`height` attributes so Xcode
  can size it; `viewBox` and every path are unchanged.
- `MemoraPlayfulSymbolInk` and `MemoraPlayfulSymbolIvory` imagesets from the
  supplied monochrome originals, for the 18/26pt contact-point comparison.
- `MemoraIconCandidate60/66/72.imageset`: supplied light and dark 1024 icon
  studies. 66% is labelled a preferred comparison, not an approved icon.
- `MemoraCurrentAppIcon.imageset`: the approved v1 light and dark icons, so the
  lab can show the real baseline beside the candidates.
- `BrandLabView` and six comparison sections: symbol sizes and monochrome,
  app-icon occupancy, current vs Paper palette, sans vs serif stand-in,
  motion timings, and the eight review gates.
- `BrandLabDecisionRegisterView`: read-only 30-item register with a local
  category filter and no approval state.
- Settings › 診断とプレビュー › 状態と復旧UIを確認 › ブランド・デザインラボ（v2.2比較）.
- `tools/checks/test_brand_lab_assets.py`: artwork hashes, symbol geometry,
  icon dimensions, DEBUG-only wiring, production-token guards and register
  counts and artwork (9 tests).
- `docs/development/brand-lab/`: light/dark, icon, palette, typography,
  motion, gates, register, filter and XXL captures with a README.
- `BRAND_IMPLEMENTATION_PLAN.md`, `BRAND_PROGRESS.md`, `BRAND_CHANGELOG.md`,
  `BRAND_ROLLBACK.md`, `BRAND_VALIDATION.md`, `BRAND_DECISIONS.md`.

### Validation

- Debug and Release simulator builds succeeded.
- Preview launched on the Bitrig iPhone 18 Pro Max simulator.
- Brand-lab asset guard: 10 tests OK; approved v1 guard: 7 tests OK; design
  token checks: 5 tests OK; motion policy: passed.
- The register filter, light/dark appearance and XXL Dynamic Type were
  exercised in the simulator.
- Production palette, AppIcon, launch screen, tab bar, recording and Live
  Activity are unchanged.

### Known issues

- The system serif does not change Japanese glyphs on the simulator; real
  Newsreader / Noto Serif JP review remains open.
- The candidate imagesets compile into the asset catalog in Release (the lab
  code does not). This is documented in the rollback.
- Device icon masking, Liquid Glass, motion cost, IME, keyboard and a full
  VoiceOver walk remain unverified.

### Unchanged

- Production palette, app icon, launch screen, wordmark usage, tab bar,
  typography, recording, Live Activity, assistant output and settings.
