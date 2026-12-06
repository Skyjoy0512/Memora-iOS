# Brand Design Lab — changelog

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
  counts (8 tests).
- `docs/development/brand-lab/`: light/dark, icon, palette, typography,
  motion, gates, register, filter and XXL captures with a README.
- `BRAND_IMPLEMENTATION_PLAN.md`, `BRAND_PROGRESS.md`, `BRAND_CHANGELOG.md`,
  `BRAND_ROLLBACK.md`, `BRAND_VALIDATION.md`, `BRAND_DECISIONS.md`.

### Validation

- Debug and Release simulator builds succeeded.
- Preview launched on the Bitrig iPhone 18 Pro Max simulator.
- Brand-lab asset guard: 8 tests OK; approved v1 guard: 7 tests OK; design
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
