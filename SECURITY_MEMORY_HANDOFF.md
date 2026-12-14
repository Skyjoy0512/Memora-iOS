# Security, reliability and release handoff

Date: 2026-12-15
Branch: `main` (main-only workflow; no new branches or worktrees)
Base: `ed4315cf`

## Start here

1. Read `SECURITY_MEMORY_PROGRESS.md`, then `SECURITY_MEMORY_VALIDATION.md`.
2. Read `bridge/README.md` and `docs/EXTERNAL_AI_BRIDGE.md`.
3. Run `cd bridge && npm test`, then
   `bash tools/checks/run-next-generation-checks.sh`.
4. Load `memora-design-review` before touching a screen.
5. Keep normal development on `main`; do not create branches/worktrees.

## What changed

- **Main-only Git rules**: `AGENTS.md`, workflow docs, rollback guides,
  handoff prompts and supervisor now require `main` and forbid new branches;
  supervisor tests pass 12/12. Active workspace is on `main`.
- **Atomic 5,000-item sync**: direct SQL finalize from staging columns; request
  and session limits separated; no legacy 500/2 MB snapshot reconstruction;
  duplicate/out-of-order/conflicting batches, stale sessions, expiry, result
  retry, empty snapshots and re-enable rules tested.
- **Sharing policy is access control**: every allowlist/folder field is in
  `policyFingerprint`; changes bump revision, persist pending removal/
  revocation/sync, revoke old mirror first, then rebuild with a strictly newer
  revision. Source deletion/privacy exclusion is detected from the manifest and
  takes the same revoke path. UI never claims confirmation before Bridge
  answers.
- **Unified Knowledge scope**: meeting, project sources (Web/YouTube/PDF/
  images/notes/files), documents, tasks and people are indexed and checked
  against folder/subfolder + privacy + sample + category rules. Existing
  `KnowledgeAccessPolicy` is applied to every evidence row; disabled content
  categories cannot leak through Knowledge/evidence/history. 12 production
  snapshots are generated and verified through real MCP responses.
- **Persistent and delta sync**: client persists sync session metadata (no
  bodies) and an item-hash manifest; server reports received/missing sequences,
  resumes sessions, detects stale bases, applies delta-only updates with
  tombstones and safely falls back to full sync. Manifest removed IDs trigger
  revoke-and-rebuild.
- **Resumable Bridge jobs on iOS**: Cloud AI calls for Bridge models use
  `/v1/jobs`; deterministic idempotency key, SQLite job ID store (no prompt/
  answer stored), polling backoff, refetch after reconnect/restart, terminal
  cleanup, suspend-safe background behavior; server prunes terminal jobs after
  7 days and recovers restart-running jobs as explicit failures.
- **Release readiness**: removed retired Always-location permission and always
  request; kept accurate When-In-Use string; privacy manifests verified in app
  and both extensions; fixed MapKit/authentication-anchor deprecations; build
  warnings reduced 11 → 1 (remaining is Xcode's Widget Extension AppIntents
  metadata warning).

## Repository and commits

- `dd9d0aa7` — enforce main-only development workflow; branch audit.
- `6f5e844b` — Bridge atomic/delta sync, sharing revocation, Knowledge scope,
  resumable jobs, tests and screenshots.
- `f0f79196` — retire always-location permission; resolve build warnings.
- Documentation/screenshot commit is the current `main` HEAD (see final report).
- Pushed to `origin/main` and `github/main`; no force-push, no history rewrite.
- Final validation: Bridge Node **29/29**; full regression **exit 0 / 345 PASS**;
  Debug and Release **success / 1 warning**; offline evaluation **pass**
  (29 tests + 18 subtests; native seven-way mock); Bitrig preview log
  `2026-12-15T01-44-45-e8250e45`.

## Branch audit and deletion candidates

Nothing was deleted. Local and remote branches were compared with `main` using
`git rev-list`, `git cherry` and content diffs.

- `feat/askai-integrated-scenarios` (11 unique commits): **deletion candidate**.
  Product-code changes are already present in newer form on `main`
  (`AIPluginExecutionPolicy+Selection.swift`, `ArtifactExportFile.swift`,
  transport/session injection, `ProjectSourceFiles` directory override,
  `WebResearchClient` session injection, expanded Ask AI scenario and artifact
  operation checks). The only absent files are two linked-worktree helper
  scripts (`compile-ios-app.sh`, `typecheck-ios-app.sh`) whose checks are
  superseded by `bitrig build` and the current runners. Do not merge the old
  branch wholesale.
- `agent/composer-compact-bsmsnkxl` (1 unique commit): **deletion candidate**;
  superseded compact-composer experiment.
- `agent/composer-current-bpm_g9zp` (1 unique commit): patch already on `main`
  according to `git cherry`; **deletion candidate**.
- `agent/intelligence-eval-audit-4sqv6o5z` (1 unique commit): patch already on
  `main` (project search exact-day evidence); **deletion candidate**.
- `agent/store-protection-qnqy5_us` (1 unique commit): patch already on `main`
  (record protection when archive unreadable); **deletion candidate**.
- All other local branches (`agent/archive-*`, `backup/*`, `bitrig/untitled-*`,
  `brand/*`, `design/*`, `feat/figma-fidelity`, `feat/ia-redesign`,
  `feat/intelligence-*`, `feat/knowledge-workspace`,
  `feat/native-polish-anti-slop`, `feat/openui-native-polish`,
  `feat/security-memory-reliability`, `feat/tab-order-askai-thinking`,
  `fix/native-sheet-fidelity`, `memory`-related `memora`) have **0 unique
  commits** vs `main` and are cleanup candidates except tags/restore points the
  user wants to keep.
- Remote non-main refs exist only for `github/feat/askai-integrated-scenarios`
  and old `github/*` mirrors; no new branch was pushed.

## Do not

- Re-add a network pairing-start endpoint without an authenticated admin design.
- Claim physical erasure of SQLite/WAL/backups; only logical revocation.
- Bypass staging finalize by sending a reconstructed >500-item JSON snapshot.
- Share Knowledge/evidence from a disabled category or out-of-scope folder.
- Delete existing remote branches without user approval.
- Create branches/worktrees for normal development or subagents; use `main`.
- Report compilation or mock results as device, real-provider, or visual proof.

## Blocked / Not Run

- Physical iPhone, Apple sign-in provisioning/Apple ID, QR camera, VoiceOver,
  Reduce Motion device checks, real Bridge on a second Mac and offline reconnect
  E2E.
- Google/email/cloud account auth (OAuth client ID, Firebase auth, account
  backend absent); Claude Code (`ANTHROPIC_API_KEY` absent).
- Real-model summary quality and 30/60/120-minute latency/memory measurements
  (provider key/budget absent); 10k/50k item benchmarks are outside 5,000 cap.
- Persistent diagnostic captures for every screen at every width; changed
  sharing screen was verified at 375/393/440 Light, 375 Dark and 375 AX XXXL.
