# AI slop audit — Memora — 2026-12-15

Status labels are literal: **Verified** means the named check ran and passed in
this pass; **Implemented** means the code exists and compiles but the end-to-end
condition was not exercised; **Blocked** means an external credential/capability
is missing; **Not Run** means no claim is made.

## 1. Baseline and scope

- Base: `bd621637` on `main`; no branch, worktree, reset, rebase or force-push.
- Review source: current `main` only.
- Added motion and reliability changes, repaired stale host checks, and recorded
  evidence. No approved Figma screen, Monochrome 1.0 token, Home/Library/Ask AI
  information architecture, folder workspace, Liquid Glass lens, composer,
  database/backup format, BYOK/Bridge boundary or privacy rule was redesigned.
- Existing accepted triage remains authoritative:
  `docs/native-polish/anti-slop-baseline.md`,
  `docs/native-polish/anti-slop-after.md`, `.unslop-anything/chart.md`.

## 2. Eight areas

| Area | Finding | Action | Status |
|---|---|---|---|
| Visual | 100 detector findings, all in the already accepted categories (fixed text in artwork/export/scaled metrics, bounded lists, full-bleed camera/splash, live status dots, two modal back gestures, one export caps label, one shared glass primitive). 0 blockers, 25 warnings, 75 accepted exceptions. | No new visual layer, card, gradient, glow or full-width material. Existing 38 after screenshots and 10 before/after comparisons remain the visual record; no layout changed this pass. | **Verified** static audit; screenshots are prior accepted evidence |
| Interaction | Motion was inconsistent: 320 ms whole-screen transitions, per-row follow-up stagger, no shared tab/reading/empty-state rule. | Added the restrained token set and one-shot modifiers described in `motion-system-2026-12-15.md`. Tab body is opacity-only; no offset, scale or blur is added to the chrome, lens, toolbar or composer, and the lens keeps only its existing selection motion. Rapid tab switching does not stack. | **Implemented + simulator video Verified**; physical-device interaction **Not Run** |
| Copy | 2,633 UI strings audited; 0 blockers, 0 warnings, 10 advisory deslop-ja hits (corpus statistics, literal design term, internal tool colon, conditional words). | Kept the accepted copy decisions. No new marketing or AI-slop copy was added. | **Verified** static copy audit |
| Intelligence | No real-model quality, latency, cost or semantic comparison exists. The 13-case generation fixture and 197-record pinned J-MeetEval subset are offline only. | Kept all evidence requirements. Ask AI still refuses unsupported answers; summary evidence validation is unchanged. Bridge retries now carry a stable operation identity so a retry resumes the same job; explicit regeneration creates a new one. | **Verified** offline policy/evaluation; real-model **Blocked** |
| Code | The review found stale host fixtures (old RootTab/Projects paths, old composer padding, old skill tool set, missing resident/undo stubs, `CloudAIService.completeStreaming` signature drift), not production defects. | Repaired the fixtures; removed an unused `bumpPolicy()`; kept one type per file and the existing model extensions. Source diffs are listed in §7. | **Verified** compile and host checks |
| Architecture | Motion was scattered per screen; Bridge job identity was content-derived only, so two explicit generations with identical text could collide. | Centralized motion in `MemoraMotion`; added `operationID` to summary/source/Ask AI calls; scoped cancellation cleanup to the current Bridge base URL; kept the evidence validator single. | **Implemented**; live second-Mac resume **Not Run** |
| Performance | `HomeMinutes` grouped every record by linearly scanning prior groups and used a `DateFormatter` per day label. At 10,000 records the full path took ~1.4 s on the host. | Dictionary-indexed grouping, per-day title cache and `Calendar` weekday names. 10,000 records: 1,422.9 → 18.9 ms (ja_JP, host median); 5,000: 594.6 → 9.7 ms. Ordering and labels verified. | **Verified** host benchmark; device frame time **Not Run** |
| Testing | The legacy quality orchestrator contained stale checks that no longer matched the shipped architecture, and the motion harness fixture was invalid. | Fixed those fixtures, added motion-policy assertions, ran the full suite, Bridge tests, offline evaluation, Debug/Release builds. Exact results in §6. | **Verified** host/simulator checks; device/VoiceOver **Not Run** |

## 3. Root causes and changes

### Interaction

The old `MemoraMotion.screen` (320 ms) was used for both navigation-scale
surfaces and small entrances. That made the app feel slower than its native
controls, and new content had no consistent rule. The new tokens separate
entrance (240 ms), tab (160 ms), reading (180 ms), empty state (200 ms) and
completion (220 ms). Reduce Motion either shows the final state immediately or
uses an opacity-only crossfade; there is no 4 pt lift or scale under Reduce
Motion.

The first-launch reveal is tied to the splash's real fade start, not a guessed
delay. This avoids the previous hard cut from the splash to the root while
keeping the splash mark's own animation.

### Bridge / memory reliability

`operationID` is now part of the request identity:

- meeting summary: the persisted `PendingSummaryJob.id`;
- source summary: one UUID per generation;
- Ask AI: the per-send request ID.

A background suspension keeps the remote Bridge job alive for a foreground
retry. Cancellation while the app is active deletes it. The cancellation cleanup
only considers records for the current Bridge base URL, and a `not_found` delete
is treated as already gone rather than retried forever. The terminal result is
re-authorized after the response arrives, so a revoked context cannot be
committed.

### Performance

The full grouping path and paged path now share the same dictionary-indexed
append. The title cache is scoped to `startOfDay`, so two records on the same day
share one label. The weekday list is fixed Japanese; it matches the existing
`M月d日（E）` output for `ja_JP`. Ranking is unchanged and parity-checked through
1,000 records.

## 4. Motion definition

| Moment | Motion | Reduce Motion |
|---|---|---|
| App launch | root fade 0→1 + 4 pt→0, 240 ms ease-out; splash crossfades out | root shown immediately; splash hides |
| Tab content | opacity 0.55→1, 160 ms; no offset/scale/blur | immediate |
| Detail reading | opacity 0→1, 180 ms, one-shot | immediate |
| Empty state | opacity 0→1, 200 ms, one-shot | immediate |
| Summary completion | opacity + 4 pt, 220 ms, once per new revision | immediate |
| Tab lens / composer / toolbar | existing native interaction; not part of content fades | native behavior unchanged |

Evidence and exact frame measurements: `docs/native-polish/motion-system-2026-12-15.md`.

## 5. Before / after

- Visual: existing before/after comparisons are in
  `docs/native-polish/comparison/`; the 38 accepted after screenshots are in
  `docs/native-polish/after/`. No screen layout changed in this pass.
- Motion: `docs/native-polish/motion/launch-reveal.mp4`,
  `tab-switch-fade.mp4` and their 50 ms contact sheets. The tab body fades in
  3–4 captured frames; the tab bar stays fixed and the lens follows only its
  existing selection motion.
- Performance: table in §2 and the expanded record in
  `docs/PERFORMANCE_OPTIMIZATION.md`.

## 6. Verification

| Check | Result | Status |
|---|---|---|
| `bitrig build` Debug, generic iOS Simulator | **BUILD SUCCEEDED**, 1 warning (Widget Extension AppIntents metadata) | **Verified** |
| `bitrig build -configuration Release`, generic iOS Simulator | **BUILD SUCCEEDED**, 1 warning (same) | **Verified** |
| `bash tools/checks/run-quality-checks.sh` final | **12/12 suites passed** (exit 0), including next-generation, design-refresh, optimization and performance-contracts | **Verified** |
| `cd bridge && npm test` | 29/29 passed | **Verified** |
| Offline evaluation (`tools/evaluation/.venv`) | 29 tests OK; native seven-way + failure paths PASS; 197 pinned records, 0 API requests | **Verified** |
| `run-bridge-snapshot-checks.py` | 12 snapshots, policy/planner/job-store checks pass | **Verified** |
| `run-cloud-session-checks.sh` | CloudSession + transport checks pass; no network/keys | **Verified** |
| Native polish | 100 findings, 0 blockers, 25 warnings, 75 accepted exceptions | **Verified** |
| UI copy | 2,633 strings, 0 blockers, 0 warnings, 10 advisory | **Verified** |
| Responsive layout | 0 blockers, 9 recorded scale-effect warnings | **Verified** static audit |
| Motion policy + motion/loading | Passed; simulator video/frames captured | **Verified** simulator |
| Performance checks | Passed; host median table above | **Verified** host |
| `run-leak-scan.sh` | Skipped: `gitleaks` is not installed | **Not Run** |

Stale checks repaired in this pass (all **Verified** after repair):

- `ProjectChatDispatchChecks` RootTab/LibraryRoute/motion fixture.
- `run-performance-checks.py` and `CollectionPerformanceChecks` HomeMinutes API.
- `SummaryPipelineChecks` `operationID` signature.
- `test_experience_presentation.py` current Home/Library/Ask AI architecture and
  auth/empty-state contracts.
- `test_chat_surface_presentation.py` composer sibling layout, rectangle hit
  target and recorder settings location.
- `ProjectMentionChecks` current `project-reading` skill tool set.
- `run-resident-lifecycle-checks.py` current model property bounds and resident
  stubs; `UndoRestorationChecks` current knowledge hooks.

## 7. Source changes

- `App/MemoraMotion.swift`, `App/ContentView.swift`, `App/MemoraLaunchView.swift`,
  `App/HomeView.swift`, `App/LibraryView.swift`, `App/SearchView.swift`,
  `App/MeetingDetailView.swift`, `App/DocumentDetailView.swift`,
  `App/ProjectSourceDetailView.swift`, `App/AIFollowUpList.swift`.
- `App/BridgeJobRunner.swift`, `App/CloudAIService.swift`,
  `App/AIEngineService.swift`, `App/MemoraModel+AI.swift`,
  `App/MemoraModel+SummaryGeneration.swift`,
  `App/MemoraModel+SourceSummary.swift`, `App/MeetingSummaryInput.swift`,
  `App/MeetingSummarizer*.swift`, `App/BridgeShareSettings.swift`.
- `App/HomeMinutes.swift`.
- `tools/checks/*` fixtures and guards listed in §6.

No `Project.json`, entitlement, Info.plist, backup schema or Keychain storage
format changed.

## 8. Blocked / Not Run

- Apple sign-in on a provisioned device; Google/email/Firebase/cloud account:
  **Blocked** by missing capability/credentials. No placeholder account.
- Claude Code: **Blocked** (`ANTHROPIC_API_KEY` absent; subscription OAuth is not
  reused).
- Real Bridge on a second Mac / physical iPhone, background reconnect and
  restart polling: **Not Run**.
- Real-model summary quality, latency, token use and cost: **Blocked** (no
  provider key/budget). Offline fixtures are not a model-quality result.
- Physical iPhone Release launch, scroll, Animation Hitches, main thread, peak
  memory and thermal behavior: **Not Run**.
- VoiceOver, keyboard at AX XXXL, Reduce Motion OS-level recording, camera/QR:
  **Not Run**.
- 10,000/50,000-item Bridge sync: outside the 5,000-item product cap; **Not Run**.
- `gitleaks` scan: **Not Run** (tool not installed).

## 9. Design proposals (not applied)

These are deliberately small and preserve the approved screens:

1. Keep the current static empty states and monochrome reading surfaces. Do not
   add a gradient, glow, illustration or looping idle animation; the remaining
   personality comes from typography, the mark and real content.
2. If more motion is requested later, add it only at a state boundary that
   already changes content (completion, failure recovery, first read). Add a
   simulator Reduce Motion recording and a 50 ms frame assertion at the same
   time; do not animate file counts or list rows.
3. Measure the motion on a physical iPhone before changing durations. The
   160–240 ms range is intentionally shorter than the old 320 ms screen
   transition; increasing it without device evidence would reintroduce the
   sluggish feel the audit found.
4. Keep the current one-assistant Ask AI surface. New capability should be
   discoverable through the existing attachment, mention and approval paths,
   not through a new mode switch or decorative greeting.

## 10. Rollback

Use `git revert` on `main` for the motion, Bridge/operation-ID, performance or
test-fixture commits individually. Do not reset or rewrite shared history. The
base for this audit is `bd621637`.
