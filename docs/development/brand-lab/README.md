# Brand Design Lab — review captures

Captured 2026-12-06 on the Bitrig iPhone 18 Pro Max simulator (iOS 27.2).
Playful Assembly, the 26pt inline mark, the 66% app icon, the Paper palette and
the journal serif were adopted into production that day. Motion scenes and
covers remain comparison candidates.

| Image | Shows |
|---|---|
| `brand-lab-top-light.png` | Post-adoption lab top: old v1 vs adopted Playful Assembly, sizes, monochrome tiles |
| `brand-lab-top-dark.png` | The same screen in dark appearance |
| `brand-lab-icons-light.png` | Monochrome 18/26pt, adopted inline 26pt, old v1 icon, 60% and adopted 66% |
| `brand-lab-palette-light.png` | Current canvas vs Paper candidate, swatches and sample controls |
| `brand-lab-typography-light.png` | System sans vs system-serif stand-in at 17pt with both line rhythms |
| `brand-lab-motion-light.png` | Four brand durations and functional timings |
| `brand-lab-register-light.png` | Decision register at 30 items (pre-adoption capture) |
| `brand-lab-register-held-light.png` | Register filtered to the three held decisions (pre-adoption capture) |
| `brand-lab-register-xxl-light.png` | Register at XXL Dynamic Type (pre-adoption capture) |
| `production-askai-empty-dark.png` | Production Ask AI empty state with the adopted 72pt mark |
| `production-spotlight-icon.png` | The adopted 66% icon through the simulator's iOS mask in Spotlight |
| `paper-library-light.png` | Production Files screen with the Paper palette |
| `paper-journal-light.png` | Production Journal with the Paper palette and serif date heading |
| `paper-projects-cover-light.png` | A production project row with the compact cover |
| `brand-motion-assembly-play.png` | The Assembly scene at its assembled frame |
| `brand-motion-synthesis-start.png` | The Synthesis scene at its four-strip start |
| `assembly-empty-final.png` | The settled Ask AI empty-state mark after the production Assembly |

The three register captures predate the adoption banner and closing-note update;
the 30-item list, filter and XXL layout are unchanged.

## What the captures support

- The supplied four-colour artwork, icon studies and wordmark are native and
  production now uses the adopted symbol and 66% icon.
- The Paper palette is now production; the lab keeps the old `#F8F8F8` canvas
  as the v1 comparison baseline. Project rows use the compact A01 cover.
- The journal serif is production. The system serif is a stand-in; Newsreader /
  Noto Serif JP remain unbundled and unverified, so the real-font question is
  still open (GATE-03).
- The register and gates are readable at XXL; the filter reduces the list from
  30 to 3 held decisions.

## What these captures do not prove

- Real-device icon masking, contrast composited with Liquid Glass, native
  drawing cost, battery, IME, keyboard, VoiceOver order, real fonts, real
  records, purchase/cloud/privacy readiness, or publication.
- 66% is now the production icon, but only the simulator's mask was inspected.
- The Paper contrast math passes; Liquid Glass compositing and real-device
  appearance were not re-measured.
- The Motion Atlas gallery player is a DEBUG study; the stills show the
  endpoint/start, not frame-by-frame native performance. Production stays
  static; the legacy A–C candidates remain in the DEBUG comparison.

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
