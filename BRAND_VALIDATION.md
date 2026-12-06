# Brand design lab — validation

Status: Phase 4 complete on 2026-12-06. Human review and device-level checks
remain open. This file records evidence, not approval.

## Environment

- Baseline: `3ab72c86a98c255fca9824433549ec629754164f`
  (`backup/pre-brand-lab-2026-12-06`).
- Implementation commit: `ba0a166f` (Add the review-only brand design lab).
- Branch: `brand/design-lab-v22`.
- iOS 27.2 SDK, Debug and Release simulator builds.
- Simulator: Bitrig iPhone 18 Pro Max, iOS 27.2; light and dark appearance.
- Review pack: `docs/brand/memora-brand-v22/` (v2.2 subset; no archive or
  prototype HTML).

## Results

| Check | Command / method | Result |
|---|---|---|
| Asset hashes, symbol geometry, icon dimensions, DEBUG-only wiring, production tokens | `python3 -B tools/checks/test_brand_lab_assets.py` | 8 tests, OK |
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
| Motion | four brand durations and functional timings; no new animation | [`brand-lab-motion-light.png`](docs/development/brand-lab/brand-lab-motion-light.png) |
| Review gates | eight gates, all 未確認 | [`brand-lab-gates-light.png`](docs/development/brand-lab/brand-lab-gates-light.png) |
| Decision register | 30 items; filter to 3 held items | [`brand-lab-register-light.png`](docs/development/brand-lab/brand-lab-register-light.png), [`brand-lab-register-held-light.png`](docs/development/brand-lab/brand-lab-register-held-light.png) |
| Dynamic Type | XXL (`extra_extra_large`) on the register | [`brand-lab-register-xxl-light.png`](docs/development/brand-lab/brand-lab-register-xxl-light.png) |
| Reduce Motion | enabled; lab is static and the existing four-candidate screen opened on its static branch | inspected, no frame capture |
| VoiceOver labels | AX tree inspection of images, cards, filters and decisions | labelled; no full VoiceOver walk |
| Production untouched | `git diff` and the two brand guards | palette, AppIcon, launch screen, tab bar, recording and Live Activity unchanged |

Full capture notes: [`docs/development/brand-lab/README.md`](docs/development/brand-lab/README.md).

## Findings

1. The system serif changes the Latin sample but not the Japanese glyphs on
   this simulator; the serif comparison therefore does not settle F03. Real
   Newsreader / Noto Serif JP files, licensing and mixed-script testing remain
   open (GATE-03).
2. The 60/66/72% icons are visible natively, but iOS home-screen masking,
   actual rendered size and contrast composited with Liquid Glass were not
   tested (GATE-01/GATE-02).
3. The lab adds no animation. The existing four-candidate thinking screen keeps
   its Reduce Motion branch; drawing cost, interruption and battery remain
   unverified (GATE-04).
4. The candidate imagesets compile into the asset catalog in both
   configurations because asset catalogs are not configuration-specific. The
   lab code itself is `#if DEBUG`; the images are unreferenced in Release.
   Removing the imagesets is part of the rollback.
5. No production token, AppIcon, launch-screen name, tab bar, recording path or
   Live Activity file changed. The only edited production file is the
   DEBUG-only navigation row in `App/StateGalleryView.swift`.

## Not tested

- Real-device home screen, Liquid Glass compositing, ProMotion, battery and
  drawing cost.
- Real fonts, Japanese serif behaviour, licensing and bundle size.
- Full VoiceOver walk, IME, hardware keyboard and multiwindow.
- Purchase, cloud, privacy, pricing and publication readiness.
- Any actual user record, network, model or audio path.

## Boundaries

Compilation and screenshots are not approval. All eight gates remain
未確認, 66% remains a preferred comparison, and G01 holds production migration
and publication until the person explicitly decides.
