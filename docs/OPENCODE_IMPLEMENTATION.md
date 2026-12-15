# Memora — OpenCode implementation and phase status

Updated 2026-12-16. This replaces the long chronological work log; earlier
progress remains in Git history. The canonical standards are
`docs/NATIVE_QUALITY.md` (UI/interaction/performance/testing), `DESIGN.md`
(visual/IA system) and `docs/ARCHITECTURE.md` (data/security/AI boundaries).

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
- Record claims with the evidence split (`Verified` / `Implemented` / `Blocked`
  / `Not Run` / `Failed`) and the named environment; never promote compilation or
  a host fixture to device/visual/API proof.

## Phase status

- **Foundation / consolidation**: complete for this pass. Native Quality is one
  canonical doc referenced by `DESIGN.md` and the shortened `AGENTS.md`;
  architecture/security boundaries are consolidated in `docs/ARCHITECTURE.md`;
  historical root plans/reports and unused documentation media were removed.
- **Native interaction**: semantic haptics only (global tap/swipe installer
  retired); drawer gesture axis lock, velocity-continuous settle/reversal and
  semantic selection feedback; tab lens/B — Flow behavior retained.
- **Reading/performance**: transcript active-line lookup uses a min-tree index
  (O(log n), exact `last { timestamp <= time }` parity for duplicates, missing,
  unsorted and non-finite timestamps; 1/3/8/24 h synthetic fixtures); timestamp
  aligns with the first speaker baseline at regular sizes and stacks at AX sizes;
  HomeMinutes paged-prefix parity is checked through 50,000 records.
- **B — Flow visibility/constraints**: centralized blocking-presentation state;
  disabled/stopped under Reduce Transparency and critical thermal, capped at
  30 fps under low power/serious thermal; approved production visuals kept.
- **Verification**: host suites, Debug/Release builds and native polish gates are
  run from `tools/checks` and `bitrig`; the local touch E2E/XCUITest runner is
  dependency-blocked by the host Xcode/CoreSimulator mismatch and is recorded,
  not treated as passed. Device/real-service/VoiceOver/GPU evidence remains
  outstanding as listed in `docs/QUALITY_TESTING.md` and `docs/IMPROVEMENT_BACKLOG.md`.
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
