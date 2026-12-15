# Anti-slop after

Date: 2026-12-14
Tool: unslop-anything `e56ffb1`, `detect.js --platform mobile`, `App/`
After the first native-polish pass.

## Counts

| Rule | Findings | Decision |
|---|---:|---|
| fixed-text-size | 56 | Artwork/export, `@ScaledMetric`, icon metric, or the scaled-font helper. No literal UI text remains outside those exceptions. |
| unvirtualized-list | 22 | Warning. Bounded forms and menus. `TeamTaskBoardView`, `JournalReviewView` and `SharedRecordView` now use lazy stacks. |
| safe-area-off | 10 | Camera, splash, mail composer, reference strip; intentional. |
| status-dot | 8 | Recording/playback/device state; intentional. |
| back-gesture | 2 | `LegalDocumentView`, `OmiPairingView`; full-screen modal surfaces with their own close control. |
| tracked-caps-label | 1 | `MeetingInfographicCanvas` export artwork. |
| glass-everywhere | 1 | `MemoraGlass.swift`, the one shared primitive. |
| **Total** | **100** | **0 blockers, 25 warnings, 75 accepted exceptions** |

## What changed

- 57 fixed-text findings addressed by `memoraFont`, explicit text styles, or
  removal of a fixed width that clipped a label.
- 3 back-gesture findings addressed. The two remaining are modal.
- Knowledge copy/icons, sidebar footer, Settings account row, Bridge pairing and
  offline state, Ask AI suggestion icon, Japanese colon spacing, and redundant
  button labels changed.

## Warnings that still need a decision

`TeamTaskBoardView`, `JournalReviewView` and `SharedRecordView` now use lazy
stacks. The remaining `unvirtualized-list` hits are bounded menus, sheets, and
detail forms. They are not large record lists and are recorded as accepted in
`.unslop-anything/chart.md`.

## Gate

`bash tools/checks/run-anti-slop-checks.sh` exits 0 with 0 blockers. The
accepted exceptions are explicit in the check, not silenced globally.

Follow-up (2026-12-15): the same 100 findings remain accepted; motion,
reliability and test evidence are in
`docs/native-polish/AI_SLOP_AUDIT_2026_12_15.md` and
`docs/native-polish/motion-system-2026-12-15.md`.
