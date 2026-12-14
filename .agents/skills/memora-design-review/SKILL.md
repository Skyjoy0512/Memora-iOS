---
name: memora-design-review
description: Review and improve Memora's SwiftUI interface, Japanese copy, motion, and generated writing without losing its approved design. Use before or after any screen, component, token, copy, navigation, motion, or prompt change; for an anti-slop audit or a responsive/accessibility pass; or when a screen feels generated, over-decorated, or hard to read. Not for backend, data-model, or build work that leaves the interface unchanged.
---

# Memora design review

Memora should look and read like one careful native iOS product. The goal is not
to remove personality or hide that AI exists; it is to remove generic AI-app
habits while keeping the monochrome brand, the reading surface, and the
information architecture.

## Read only what the task needs

Always read `AGENTS.md` and the current `DESIGN.md` architecture section first.
Then load one or two references:

- Visual direction, brand limits, anti-slop: `references/brand.md`,
  `references/anti-slop.md`.
- A screen or component: `references/native-ios.md`,
  `references/typography.md`, `references/layout.md`,
  `references/accessibility.md`.
- Copy or a generated-answer change: `references/japanese-copy.md`.
- Motion: `references/motion.md`.
- A Figma frame: `references/figma-fidelity.md` before any Figma call.
- Before declaring done: `references/quality-gate.md`.

Do not load every reference for a one-line change.

## Rule order

1. The person's latest explicit request.
2. Data protection, security, privacy, and accessibility requirements.
3. A Figma frame whose `node.devStatus.type` is `READY_FOR_DEV`.
4. Memora brand and design system (`DESIGN.md`, `docs/BRANDING.md`,
   `MemoraPalette`, `MemoraTypography`, `MemoraSpacing`, `MemoraIcon`).
5. Approved interactions already in the app.
6. Apple Human Interface Guidelines.
7. Memora anti-slop rules.
8. External design skill advice.

An external skill never overrides 1–6. If you depart from an approved design,
record why and what it affects in `docs/native-polish/design-review.md`.

## Protected

Do not restyle, rename, or remove these to satisfy a generic rule:

- the monochrome palette, logo, symbol, wordmark, app icon, project covers;
- Home / Library / Ask AI as three icon-only tabs, in that order;
- the moving Liquid Glass selection lens and its filled-glyph clip;
- recording start/stop, the recording sheet's live meter, and the composer;
- approved Figma screens and their native sheet geometry;
- the reading surface (summary body, transcript, citations, audio links).

Removing decoration is not the same as removing identity. Keep Memora-specific
expression and remove only the generic pattern around it.

## Workflow

1. **Inventory.** Name the screens in scope and classify each as approved Figma,
   own implementation, shared component, system UI, or debug-only. A debug-only
   screen must not appear in Release.
2. **Purpose.** Write one line per screen: why it opens, the one thing it must
   show, the one action it must offer, and what may stay secondary. Do not add
   a card, badge, hero, or explanation that does not serve that line.
3. **Evidence.** Look at the running app when possible: 375, 393, and 440 pt,
   Light and Dark, Large and AX XXXL text, keyboard, empty, loading, error,
   long content. A still image is not interaction evidence.
4. **Code read.** Check hierarchy, fixed sizes, nested cards, repeated
   templates, one-off modals, double animation, hidden native gestures, touch
   targets, labels, and state coverage.
5. **Copy read.** Apply `references/japanese-copy.md`. Shorten only what can be
   shortened without losing privacy, billing, safety, or reversibility facts.
6. **Fix in passes.** Shared tokens and components first, then the screen, then
   copy. Keep changes reviewable and commit them in meaningful units.
7. **Verify.** Build Debug and Release, run the checks, compare before/after
   screenshots and a short recording for motion, and state what was not run.
8. **Record.** Update the matching `docs/native-polish/*.md` file with measured
   results. Do not mark Implemented as Verified.

## Commands

From the project root:

```bash
bash .agents/skills/memora-design-review/scripts/audit-ui
bash .agents/skills/memora-design-review/scripts/audit-copy
bash .agents/skills/memora-design-review/scripts/validate-design
```

`audit-ui` runs the deterministic detector and the layout/anti-slop guards.
`audit-copy` runs the Japanese UI-copy rules. `validate-design` runs both plus
the host design checks. Warnings need a decision; blockers stop the change.

## Output

Every review leaves:

- a finding list with screen, severity (`Blocker`, `Warning`,
  `Review Required`), evidence, and the fix;
- before/after paths under `docs/native-polish/`;
- the commands run and their real result;
- remaining `Blocked` or `Not Run` items.

Never claim visual, device, VoiceOver, or model-quality validation that was not
actually performed.
