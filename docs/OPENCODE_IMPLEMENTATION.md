# Memora — OpenCode implementation and phase status

Updated 2026-12-19. This replaces the long chronological work log; earlier
progress remains in Git history. The canonical standards are
`docs/NATIVE_QUALITY.md` (UI/interaction/performance/testing), `DESIGN.md`
(visual/IA system), `docs/ARCHITECTURE.md` (data/security/AI boundaries) and
`docs/QUALITY_TESTING.md` (modes, evidence and artifact policy).

## Workflow

- Work directly on `main`; never branch, force-push or rewrite history.
- Read `AGENTS.md` for repository rules and `docs/CODEX_OPENCODE_WORKFLOW.md` for
  the bounded supervisor workflow (`/opt/homebrew/bin/python3.12 tools/supervisor/run.py`).
- Before UI/design-token/copy/motion changes load the `memora-design-review`
  skill, run `bash tools/checks/run-native-polish-checks.sh`, and update evidence
  under `docs/native-polish/`.
- After app-affecting changes: build with `bitrig build`, run relevant host
  suites, update `bitrig preview -platform iOS`, and commit/push only intended
  files.
- Run the autonomous QA loop (implement → host/static checks → `bitrig build` →
  dedicated simulator UI operation → screenshots/logs → visual evaluation →
  regression → fix/re-verify → final diff → commit/push `main`) using Quick,
  Standard or Full mode from the change scope. Never delete/weaken a failing test
  to pass; stop after two same-cause repair attempts and record the gap.
- Record claims with the evidence split (`Verified` / `Implemented` / `Blocked`
  / `Device Pending` / `Not Run` / `Failed`) and the named environment; never
  promote compilation or a host fixture to device/visual/API proof. Do not wait
  or poll for a physical device; operate one only with explicit permission.

## Phase status

- **Foundation / consolidation**: complete for this pass. Native Quality is one
  canonical doc referenced by `DESIGN.md` and the shortened `AGENTS.md`;
  architecture/security boundaries are consolidated in `docs/ARCHITECTURE.md`;
  historical root plans/reports and unused documentation media were removed.
- **Native interaction**: semantic haptics only (global tap/swipe installer
  retired); drawer gesture axis lock, velocity-continuous settle/reversal and
  semantic selection feedback; tab lens/B — Flow behavior retained.
- **Reading/performance**: transcript active-line lookup uses a cached min-tree
  index (`TranscriptActiveSegmentIndexCache`, rebuilt only when segment
  identities/timestamps change; O(log n) lookup, exact
  `last { timestamp <= time }` parity for duplicates, missing, unsorted and
  non-finite timestamps; 1/3/8/24 h synthetic fixtures); timestamp aligns with
  the first speaker baseline at regular sizes and stacks at AX sizes; HomeMinutes
  paged-prefix parity is checked through 50,000 records.
- **B — Flow visibility/constraints**: centralized blocking-presentation state;
  disabled/stopped under Reduce Transparency and critical thermal, capped at
  30 fps under low power/serious thermal; approved production visuals kept.
- **Autonomous QA (2026-12-19)**: CoreSimulator `1215.3` matches Xcode 27.3
  `simctl` again; Bitrig 0.37.2 Simulator Use operates the built-in simulator,
  and the existing `tests/` E2E runner works on a dedicated Xcode simulator with
  a Bitrig-built app. `tools/checks/run-qa-mode.py` defines Quick/Standard/Full
  modes, `tools/checks/visual_regression.py` compares deterministic captures
  against minimal reviewed baselines, and logs/screenshots/videos stay under the
  external artifact policy. Verified deterministic journeys include root tab
  navigation, screen samples, accessibility/polish, chat/agent approval, capture
  menu layout, recording lifecycle, draft protection, summary modes/recovery/
  polish/one-tap and archive/project persistence; the native document-picker
  cancel E2E remains a documented simulator-driver `Blocked` gap (manually
  verified in the built-in simulator). Quick, Standard and Full modes were all
  run to completion: Full exited 0 with 11 Verified, 0 Failed, 0 Blocked and
  1 Device Pending (12/12 host suites, Debug/Release builds, 29 E2E tests,
  18/18 visual baselines, leak scan clean). Physical-device/real-service/
  VoiceOver/GPU evidence remains Device Pending or not run as listed in
  `docs/QUALITY_TESTING.md` and `docs/IMPROVEMENT_BACKLOG.md`.
- **Backlog**: see `docs/IMPROVEMENT_BACKLOG.md`.

## Canonical references

- `docs/NATIVE_QUALITY.md` — UI, Liquid Glass, interaction, motion, haptics,
  reading, accessibility, performance, tests, anti-slop, UI DoD.
- `DESIGN.md` — current visual and information architecture specification.
- `docs/ARCHITECTURE.md` — data, privacy/security, AI/Bridge/MCP, feature flags.
- `docs/QUALITY_TESTING.md` — suites, evidence limits and environment blockers.
- `docs/THIRD_PARTY.md`, `docs/PRICING.md`, `docs/BRANDING.md`,
  `docs/LUCIDE_ICONS.md`, `docs/CONNECTOR_LOGOS.md`.
- Feature docs: Ask AI, MCP, Live conversation, adaptive summary, Figma,
  design review evidence under `docs/` as indexed by `AGENTS.md`.
