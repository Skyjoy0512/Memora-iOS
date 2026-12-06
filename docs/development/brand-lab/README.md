# Brand Design Lab — review captures

Captured 2026-12-06 from the DEBUG build on the Bitrig iPhone 18 Pro Max
simulator (iOS 27.2). The lab is review-only: no production token, app icon,
launch screen, recording UI or Live Activity was changed.

| Image | Shows |
|---|---|
| `brand-lab-top-light.png` | Introduction, v1 vs Playful Assembly, optical sizes, monochrome tiles |
| `brand-lab-top-dark.png` | The same screen in dark appearance |
| `brand-lab-icons-light.png` | Monochrome 18/26pt, inline answer at 26pt, current icon |
| `brand-lab-icon-occupancy-light.png` | v1 plus 60/66/72% icon studies in light and dark |
| `brand-lab-palette-light.png` | Current canvas vs Paper candidate, swatches and sample controls |
| `brand-lab-typography-light.png` | System sans vs system-serif stand-in at 17pt with both line rhythms |
| `brand-lab-motion-light.png` | Four brand durations and functional timings |
| `brand-lab-gates-light.png` | The eight review gates, all marked 未確認 |
| `brand-lab-register-light.png` | Decision register at 30 items |
| `brand-lab-register-held-light.png` | Register filtered to the three held decisions |
| `brand-lab-register-xxl-light.png` | Register at XXL Dynamic Type |

## What the captures support

- The supplied four-colour artwork, icon studies and wordmark can be compared
  natively without altering production.
- The warm Paper palette is visibly different from the live `#F8F8F8` canvas;
  the lab labels it 未承認 and offers no apply action.
- The system serif changes the Latin sample but leaves Japanese glyphs on the
  environment fallback. Newsreader / Noto Serif JP remain unbundled and
  unverified, so this capture does not settle F03.
- The register and gates are readable at XXL; the filter reduces the list from
  30 to 3 held decisions.

## What these captures do not prove

- iOS home-screen icon masking, contrast composited with Liquid Glass, native
  drawing cost, battery, IME, keyboard, VoiceOver order, real fonts, real
  records, purchase/cloud/privacy readiness, or publication.
- 66% is a preferred comparison point only. No icon is adopted.
- A still image cannot prove motion behaviour. Reduce Motion was enabled for a
  pass and the lab itself has no animation; the existing four-candidate screen
  was opened with its indicators on their static branch. No frame capture was
  taken.

## Reproduce

1. Build Debug and open the preview: `bitrig preview -platform iOS`.
2. Open Settings › 診断とプレビュー › 状態と復旧UIを確認 ›
   ブランド・デザインラボ（v2.2比較）.
3. Use the simulator's appearance, Dynamic Type and Reduce Motion settings.
4. Run the guards:

```sh
python3 -B tools/checks/test_brand_lab_assets.py
python3 -B tools/checks/test_sidebar_brand_assets.py
python3 -B tools/checks/test_design_tokens.py
python3 -B tools/checks/check-motion-policy.py
```
