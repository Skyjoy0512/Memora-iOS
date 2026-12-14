# Anti-slop baseline

Date: 2026-12-14
Tool: unslop-anything
`e56ffb1` (`detect.js`, `--platform mobile`, `App/`)
Before any polish change.

## Counts

| Rule | Findings |
|---|---:|
| fixed-text-size | 113 |
| unvirtualized-list | 25 |
| safe-area-off | 10 |
| status-dot | 8 |
| back-gesture | 5 |
| tracked-caps-label | 1 |
| glass-everywhere | 1 |
| **Total** | **163** |

Files scanned: 1566. One resource (`App/Resources/JSONRenderRuntime.html`) was skipped.

## What was real

- Fixed UI text in Auth, Omi, Home cards/rows, capture, device troubleshooting,
  and the sidebar ignored Dynamic Type. Some hits were false positives: a
  `@ScaledMetric` variable, an icon metric, a poster/share-card canvas, or a
  UIKit tab-bar attribute.
- Five screens hid the system back button. Three of them were pushed screens,
  so the edge-swipe gesture was lost.
- The sidebar footer put a large new-chat CTA at the right and the Settings gear
  as a tiny badge on the avatar, contrary to the documented bottom-right entry.
- The Knowledge screens used a brain glyph, the abstract word 「知識」, and a
  long generic progress sentence.
- Bridge pairing put manual URL/fingerprint fields before QR.

## What was not a defect

- Status dots in recording, playback, and device rows are live state signals.
- Full-bleed camera, splash, mail composer, and the custom reference tab strip
  intentionally ignore safe areas.
- The one `glass-everywhere` hit is `MemoraGlass.swift`, the shared primitive.
- The tracked-caps label is inside `MeetingInfographicCanvas`, an export artwork.
- `unvirtualized-list` on a bounded form or a three-item menu is not a large
  record list; it is recorded as a warning, not a blocker.

## Baseline screenshots

- `before/home-375.png`
- `before/library-375.png`
- `before/askai-375.png`
- `before/folder-375.png`
- `before/sidebar-375.png`
- `before/settings-375.png`
- `before/ai-model-375.png`
- `before/bridge-connected-375.png`
