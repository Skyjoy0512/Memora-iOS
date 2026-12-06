# Memora Brand Design Lab — implementation plan

Status: Phase 6 complete (2026-12-06) — Playful Assembly, the 26pt inline mark
and the 66% app icon are in production. Phase 5 continues for the remaining
candidates. Branch `brand/design-lab-v22`. Restore point
`backup/pre-brand-lab-2026-12-06` at `3ab72c86`.

## Objective

Make the supplied `Memora Brand Master v2.2` review material comparable on
iPhone without changing what the production app shows. The pack is
design-review-only: it forbids GitHub changes, a Bitrig migration instruction,
recording / Live Activity changes and publication. The approved v1 identity
stays in place; v2.2 is presented as candidates with their decision IDs and
review gates.

The deliverable is a DEBUG-only lab reached from
Settings › 診断とプレビュー › 状態と復旧UIを確認 › ブランド・デザインラボ（v2.2）.
It reads no user records, writes nothing, calls no network and applies no
setting. Closing the screen leaves production untouched.

## Source of record

- `docs/brand/memora-brand-v1/` — approved identity in production.
- `docs/brand/memora-brand-v22/` — supplied v2.2 review pack (selected files;
  `archive/` and prototype HTML intentionally not imported).
- `DECISIONS.md` outranks `MASTER_TOKENS.json`; scoped specifications come
  after those, and archived originals are history only.

## Guardrails

1. Do not retint, redraw, re-proportion or re-letter the symbol, wordmark or
   app icon. Bundle supplied artwork; geometry stays byte-identical or is a
   direct raster of it.
2. Do not alter `MemoraPalette`, app icons, launch screen, tab bar, typography,
   recording, Live Activity, assistant output or any production setting.
3. No persisted approval. No “apply” action. Every candidate is labelled
   `未承認` / `比較候補`.
4. No user data, no model, no network. The lab is static fixtures only.
5. Keep the screen behind `#if DEBUG`, like the existing motion comparison.
6. Fonts are not bundled (the pack ships none). Use the system serif as a
   labelled stand-in and keep the real-font question open.

## Phases and tasks

### Phase 0 — Baseline and restore point

- T0.1 Tag the clean baseline; confirm working tree clean.
- T0.2 Inventory the v2.2 pack from `manifest.json`; copy only the files the
  lab needs.
- T0.3 Record decisions and rollback steps.

### Phase 1 — Asset bridge

- T1.1 Add `MemoraPlayfulSymbol` imageset from the supplied `color.svg`.
  Add only `width`/`height` root attributes for Xcode; paths and viewBox do not
  change, and a check compares path data with the supplied source.
- T1.2 Add `MemoraIconCandidate60/66/72` imagesets from the supplied light and
  dark 1024 PNGs.
- T1.3 Add `MemoraCurrentAppIcon` imageset from the approved v1 1024 PNGs.
- T1.4 Add `tools/checks/test_brand_lab_assets.py` to guard hashes, geometry,
  dimensions and the absence of production wiring.
- T1.5 Add the supplied ink and ivory variants for the 18/26pt contact-point
  comparison. Paths stay byte-identical; only the SVG envelope changes.

### Phase 2 — Lab screen

- T2.1 `BrandLabCatalog.swift`: typed mirror of the reviewed tokens and gates.
- T2.2 Symbol comparison: v1 baseline vs Playful Assembly at 18/24/26/28/32/48,
  ink/ivory at 18/26, and a live inline-answer mock at 24/26/28.
- T2.3 App-icon comparison: v1 baseline vs 60/66/72 in light and dark, with
  66 marked as the preferred comparison only.
- T2.4 Palette comparison: current canvas vs Paper warm palette, forced light
  and dark, with the measured contrast notes.
- T2.5 Typography comparison: system sans vs system serif stand-in at the
  reviewed size and line height.
- T2.6 Motion summary and a link to the existing four-candidate screen.
- T2.7 Review gates and decision register (read-only).

### Phase 3 — Integration

- T3.1 Link the lab from `StateGalleryView`.
- T3.2 No change to production navigation or settings.

### Phase 4 — Verification

- T4.1 `bitrig build -platform iOS` (warnings inspected).
- T4.2 `python3 -B tools/checks/test_brand_lab_assets.py`.
- T4.3 Existing brand guard `test_sidebar_brand_assets.py`.
- T4.4 Launch in the Bitrig simulator, open the lab, capture light/dark, icon,
  palette, typography, motion, gates and register screenshots; check Dynamic
  Type XXL, the register filter, Reduce Motion and VoiceOver labels.
- T4.5 Write evidence into `BRAND_VALIDATION.md` and
  `docs/development/brand-lab/README.md`; commit.

### Phase 5 — Review handoff

- T5.1 Compare the rendered lab against v2.2 specs; record any visual gaps.
- T5.2 Leave approval to the person. No candidate reaches production without
  an explicit instruction.

### Phase 6 — Production adoption (approved 2026-12-06)

The person asked to apply the brand after reviewing the lab. The approved
scope is the selected direction (B02), the 26pt inline mark (B03) and the
recommended 66% icon (B04). The maintained baselines and the unverified
candidates stay as they were.

- T6.1 Replace `MemoraSymbol` with the supplied four-colour artwork; keep the
  old v1 mark in `MemoraLegacySymbol` and the v1 docs for the lab baseline.
- T6.2 Update `MemoraBrandTokens` to 100×96, 26pt inline, 72pt empty state,
  66% icon occupancy. Move the old geometry to
  `MemoraLegacyBrandTokens` for the DEBUG motion comparison.
- T6.3 Replace `AppIcon.appiconset` light/dark with the supplied 66% PNGs;
  keep the launch screen on `MemoraSymbol`.
- T6.4 Update the lab labels, the adoption banner and the decision register
  note; keep the palette, serif, motion and cover candidates unapplied.
- T6.5 Update the v1 and lab guards for the new asset hashes, dimensions,
  token values and icon adoption.
- T6.6 Build Debug/Release, run the guards, preview, inspect the Ask AI empty
  state, the Spotlight icon mask and the lab both appearances; record evidence.

## Acceptance

- The adopted surfaces — the Playful Assembly symbol, 26pt inline mark, 72pt
  Ask AI empty state, 100pt launch mark and 66% light/dark app icons — are live
  and use the supplied artwork without redrawing.
- The comparison candidates — Paper palette, serif editorial type, brand
  motion scenes and covers — remain labelled and unapplied.
- The maintained baselines — `#F8F8F8` canvas, system sans, wordmark, tab bar,
  recording and Live Activity — are unchanged.
- The lab builds and opens on iPhone, in light and dark, at large text sizes.
- All supplied artwork is byte-identical to the pack (or a direct raster with
  source hash recorded); no archive or prototype is bundled.
- Review gates and decision IDs are visible and accurately labelled, with the
  adoption noted separately.
- Build, asset checks, brand guards, design/motion checks and captured
  screenshots are recorded in `BRAND_VALIDATION.md`.

## Out of scope / holds

Adopting the Paper palette, serif type, brand motion scenes or covers,
recording / Live Activity redesign, publication, real font packaging, App Store
listing artwork/submission, Liquid Glass compositing verification, and any
claim of device-level approval. The symbol and 66% icon are adopted; the rest
of the register remains a review record.
