# Brand design lab — validation

Status: Phase 4 complete on 2026-12-06. Human review and device-level checks
remain open. This file records evidence, not approval.

## Environment

- Baseline: `3ab72c86a98c255fca9824433549ec629754164f`
  (`backup/pre-brand-lab-2026-12-06`).
- Implementation commits: `ba0a166f` (lab), `69b1d263` (validation record),
  `562879d9` (production adoption), `52bb56ad` (tab frost), `30f5a747`
  (Paper palette + journal serif), `a563122d` (artwork gallery), `9f5287e3` (compact covers), `54ec2ade` (motion atlas), `b2c4eb02` (widget brand), `2ffbede5` (production Assembly), `70749ec7` (Retrieval highlight).
- Branch: `brand/design-lab-v22`.
- iOS 27.2 SDK, Debug and Release simulator builds.
- Simulator: Bitrig iPhone 18 Pro Max, iOS 27.2; light and dark appearance.
- Review pack: `docs/brand/memora-brand-v22/` (v2.2 subset; no archive or
  prototype HTML).

## Production adoption — 2026-12-06

The person asked to apply the reviewed brand. The approved scope is Playful
Assembly, the 26pt inline mark and the 66% app icon. The comparison candidates
and the maintained baselines are unchanged.

| Check | Method | Result |
|---|---|---|
| Adopted symbol | `MemoraSymbol` SVG path-for-path equals the supplied v2.2 `color.svg`; 100×96 viewBox | passed |
| Legacy baseline | Old v1 mark kept as `MemoraLegacySymbol`; old geometry in `MemoraLegacyBrandTokens` | passed |
| App icon | `AppIcon` light/dark bytes equal the supplied 66% PNGs; 1024×1024 opaque RGB | passed |
| Tokens | 100×96, 26pt inline, 72pt empty state, 66% occupancy | guarded |
| Launch wiring | `UILaunchScreen.UIImageName` remains `MemoraSymbol`; the in-app launch view uses the same asset | wired |
| Debug build | `bitrig build … -configuration Debug` | succeeded, 12 pre-existing warnings |
| Release build | `bitrig build … -configuration Release` | succeeded, 12 pre-existing warnings |
| Preview | `bitrig preview -platform iOS` | succeeded |
| Ask AI empty state | production capture | [`production-askai-empty-dark.png`](docs/development/brand-lab/production-askai-empty-dark.png) |
| Icon mask | Spotlight shows the 66% icon through the simulator's rounded mask | [`production-spotlight-icon.png`](docs/development/brand-lab/production-spotlight-icon.png) |
| Lab refresh | adopted vs legacy labels, 26pt inline, adopted 66% icon | [`brand-lab-top-light.png`](docs/development/brand-lab/brand-lab-top-light.png), [`brand-lab-icons-light.png`](docs/development/brand-lab/brand-lab-icons-light.png) |
| Paper palette | `MemoraPalette` warm surfaces/status colours; `test_design_tokens.py` contrast | passed; [`paper-library-light.png`](docs/development/brand-lab/paper-library-light.png) |
| Journal serif | `editorialTitle` / `editorialBody` on the Journal; Ask AI/minutes/controls stay sans | passed; [`paper-journal-light.png`](docs/development/brand-lab/paper-journal-light.png) |
| Artwork gallery | Eight supplied SVGs in the lab plus a compact-cover sample; guards | 9 tests OK |
| Compact project cover | 44×25 in list rows / 64×36 in cards; FNV-1a over project UUID | [`paper-projects-cover-light.png`](docs/development/brand-lab/paper-projects-cover-light.png) |
| Motion Atlas gallery | Four scenes from 96-point contours/keyframes; one-shot, scrub, Reduce Motion | [`brand-motion-assembly-play.png`](docs/development/brand-lab/brand-motion-assembly-play.png), [`brand-motion-synthesis-start.png`](docs/development/brand-lab/brand-motion-synthesis-start.png) |
| Assembly in production | Ask AI empty-state orb joins once; settles static; Reduce Motion final frame | [`assembly-empty-final.png`](docs/development/brand-lab/assembly-empty-final.png) |
| Retrieval in production | First answer source row gets a 180ms selection highlight; no row movement; Reduce Motion skipped | static check; build passed |
| Widgets | Today / Ask AI / Project use the adopted mark and Paper background; widget asset catalog contains the symbol | build passed; static guard passed |
| Guards | `test_sidebar_brand_assets.py`, `test_brand_lab_assets.py`, `test_design_tokens.py`, `check-motion-policy.py` | all passed |
| Production frame | Wordmark, tab bar, recording and Live Activity | unchanged |

Findings:

- The Paper palette is adopted; the secondary ink is `#6B685F`, six values
  darker than the pack's `#716E65`, to keep 4.5:1 on the warm selection. The
  36-combination contrast math passes; real-device Liquid Glass compositing is
  still unverified.
- The journal serif is the iOS system serif, not Newsreader / Noto Serif JP.
  Japanese glyphs follow the system fallback; real font licensing and mixed
  script remain open (GATE-03).
- The simulator's Spotlight result shows the 66% icon with a rounded mask; the
  real home screen, tinted appearance and device-level mask remain unverified.
- The launch screen shares the `MemoraSymbol` asset and was build-verified, but
  the brief system launch frame was not captured.
- The adopted mark is four-colour in both appearances; no separate dark artwork
  is required by the supplied pack.
- The 26pt inline mark changes the answer action and thinking rows from the
  wide v1 silhouette to the square assembly; both were inspected in the lab
  and the Ask AI empty state was inspected in production.

## Review-phase results (before adoption)

The table below records the lab validation completed before the person asked
for production adoption. The adoption evidence is in the section above.

## Results

| Check | Command / method | Result |
|---|---|---|
| Asset hashes, symbol geometry, icon dimensions, DEBUG-only wiring, production tokens | `python3 -B tools/checks/test_brand_lab_assets.py` | 10 tests, OK |
| Approved v1 artwork and AppIcon guard | `python3 -B tools/checks/test_sidebar_brand_assets.py` | 7 tests, OK |
| Design token contracts and contrast math | `python3 -B tools/checks/test_design_tokens.py` | 5 tests, OK |
| Motion policy (Reduce Motion gates, no `repeatForever`) | `python3 -B tools/checks/check-motion-policy.py` | passed |
| Build (iOS Simulator, Debug) | `bitrig build -destination 'generic/platform=iOS Simulator' -configuration Debug` | succeeded, 12 pre-existing warnings, none from the lab |
| Build (iOS Simulator, Release) | `bitrig build -destination 'generic/platform=iOS Simulator' -configuration Release` | succeeded, 12 pre-existing warnings |
| Preview and launch | `bitrig preview -platform iOS` | succeeded, launched in Bitrig's simulator |
| Navigation | Settings › 診断とプレビュー › 状態と復旧UIを確認 › ブランド・デザインラボ（v2.2比較） | opened |
| Light appearance | simulator capture | [`brand-lab-top-light.png`](docs/development/brand-lab/brand-lab-top-light.png) |
| Dark appearance | simulator capture | [`brand-lab-top-dark.png`](docs/development/brand-lab/brand-lab-top-dark.png) |
| Symbol sizes and monochrome | 18/24/26/28/32/48pt; ink/ivory 18/26pt | [`brand-lab-icons-light.png`](docs/development/brand-lab/brand-lab-icons-light.png) |
| Icon studies | 60/66/72% light and dark beside v1 | [`brand-lab-icon-occupancy-light.png`](docs/development/brand-lab/brand-lab-icon-occupancy-light.png) |
| Palette | current vs Paper, light and dark toggle, sample surfaces | [`brand-lab-palette-light.png`](docs/development/brand-lab/brand-lab-palette-light.png) |
| Typography | system sans 17/1.75 vs system serif 17/1.85, hierarchy and citation row | [`brand-lab-typography-light.png`](docs/development/brand-lab/brand-lab-typography-light.png) |
| Motion (review phase) | four brand durations and functional timings | [`brand-lab-motion-light.png`](docs/development/brand-lab/brand-lab-motion-light.png) |
| Review gates | eight gates, all 未確認 | [`brand-lab-gates-light.png`](docs/development/brand-lab/brand-lab-gates-light.png) |
| Decision register | 30 items; filter to 3 held items | [`brand-lab-register-light.png`](docs/development/brand-lab/brand-lab-register-light.png), [`brand-lab-register-held-light.png`](docs/development/brand-lab/brand-lab-register-held-light.png) |
| Dynamic Type | XXL (`extra_extra_large`) on the register | [`brand-lab-register-xxl-light.png`](docs/development/brand-lab/brand-lab-register-xxl-light.png) |
| Reduce Motion | enabled; lab is static and the existing four-candidate screen opened on its static branch | inspected, no frame capture |
| VoiceOver labels | AX tree inspection of images, cards, filters and decisions | labelled; no full VoiceOver walk |
| Pre-adoption production | `git diff` and the two brand guards | palette, AppIcon, launch screen, tab bar, recording and Live Activity were unchanged at that point |
| Paper / serif adoption | `MemoraPalette`, launch background and journal type | adopted after this review table; see the section above |

Full capture notes: [`docs/development/brand-lab/README.md`](docs/development/brand-lab/README.md).

## Findings

1. The system serif changes the Latin sample but not the Japanese glyphs on
   this simulator; the serif comparison therefore does not settle F03. Real
   Newsreader / Noto Serif JP files, licensing and mixed-script testing remain
   open (GATE-03).
2. The 66% icon is now adopted. Its simulator Spotlight mask was inspected;
   the real home screen, tinted appearance, actual rendered size and contrast
   composited with Liquid Glass remain untested (GATE-01/GATE-02).
3. The Motion Atlas gallery adds a DEBUG-only animation from the reviewed
   contours; production thinking stays static. Drawing cost, interruption and
   battery remain unverified (GATE-04). The legacy A–C thinking candidates
   keep their Reduce Motion branch.
4. The comparison imagesets compile into the asset catalog in both
   configurations because asset catalogs are not configuration-specific. The
   lab code itself is `#if DEBUG`; the comparison images are unreferenced in
   Release. The adopted `MemoraSymbol` and AppIcon are production references.
5. The adoption changed the symbol, inline sizes, launch asset and AppIcon.
   The palette, system sans, wordmark, tab bar, recording and Live Activity are
   unchanged. The only production Swift files touched are the brand components
   and the DEBUG-only gallery row.

## Not tested

- Real-device home screen, Liquid Glass compositing, ProMotion, battery and
  drawing cost.
- Real fonts, Japanese serif behaviour, licensing and bundle size.
- Full VoiceOver walk, IME, hardware keyboard and multiwindow.
- Purchase, cloud, privacy, pricing and publication readiness.
- Any actual user record, network, model or audio path.

## Boundaries

Compilation and screenshots are not approval. The symbol, 26pt inline mark and
66% icon were adopted on the person's explicit instruction, and the person
asked for the finished brand to be merged into `main` and pushed to GitHub on
2026-12-06. The remaining comparison candidates stay in the lab, and publication
remains held (G01). Real-device mask, Liquid Glass, fonts, motion cost and a
full VoiceOver walk remain open.
