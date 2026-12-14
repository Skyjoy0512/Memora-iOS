# Native polish plan

Date: 2026-12-14
Branch: `feat/native-polish-anti-slop`
Base: `d56da350` (`fix/native-sheet-fidelity`)
Backup tag: `backup/pre-native-polish-2026-12-14`

## Mission

Make Memora read and feel like a carefully made native iOS product without
removing its monochrome identity, its three-place navigation, its recording
flow, or its approved Figma surfaces. Prefer finishing existing screens over
adding features.

## Non-negotiable order

1. The person's latest request.
2. Privacy, security, access, and accessibility.
3. `READY_FOR_DEV` Figma frames.
4. Memora brand and design system.
5. Existing approved interactions.
6. Apple HIG.
7. Memora anti-slop rules.
8. Advice from an external skill.

## Phases

| Phase | Work | Status |
|---|---|---|
| 0 | Preserve the branch, record the baseline build/tests/screens | Verified |
| 1 | Evaluate external skills and record versions/licenses | Verified |
| 2 | Build `memora-design-review` with references and scripts | Implemented |
| 3 | Audit every screen group and remove generic patterns | In Progress |
| 4 | Improve priority screens (Home, Library, record, note, Ask AI, Knowledge, Bridge, Marketplace, Settings) | In Progress |
| 5 | Japanese UI copy pass | In Progress |
| 6 | Generation quality policy and evaluation set | Implemented; model comparison Not Run |
| 7 | Figma fidelity and visual regression | Partially verified |
| 8 | Permanent quality gate and AGENTS.md hook | Implemented |
| 9 | Regression protection for Intelligence, Bridge, auth, calendar, device | Not Run |
| 10 | Final build, tests, screenshots, handoff | In Progress |

## Scope guard

- Do not add a new main tab, a dashboard, a marketing hero, or a second design
  language.
- Do not change the brand symbol, wordmark, app icon, tab order, or lens.
- Do not remove a privacy, billing, sharing, or irreversible-action explanation
  to shorten copy.
- Do not treat compilation as visual or device verification.
- Do not enable paid calls, external credentials, or an unimplemented service to
  make a screen look complete.

## Definition of done

- Blockers from the native-polish gate are zero.
- Debug and Release build; the full regression runner exits 0.
- 375/393/440, Light/Dark, Large/AX text, keyboard, empty/loading/error and one
  motion recording are checked or recorded as Not Run with the reason.
- The Figma-approved screens are unchanged unless this document records the
  reason and the approval.
- The preview is refreshed and the branch is pushed.
