# Intelligence Layer — handoff

> **Current handoff:** `INTELLIGENCE_COMPLETION_HANDOFF.md` on
> `feat/intelligence-completion`. This file records the first session and is
> kept for history.

## Session 2 — UI fidelity branch (2026-12-13)

- Work branch: `feat/figma-fidelity`, base `68d55d08`; recovery tag
  `backup/pre-figma-fidelity`.
- Current live status: `UI_IMPLEMENTATION_PROGRESS.md` and
  `INTELLIGENCE_COMPLETION_PROGRESS.md`; visual results:
  `UI_VISUAL_VALIDATION.md`.
- P0 changes: semantic status predicates, projection/brief/context/living
  document separation, stale-proposal withdrawal, cross-meeting evidence union,
  fail-closed privacy audit.
- The Figma MCP session is recorded in `UI_FIGMA_MAPPING.md`; temporary asset
  URLs are not used in app code.

## Start state

- Branch `feat/ia-redesign` at `cf65070b`, matching `github/feat/ia-redesign`.
- Working tree had one modified binary capture, `docs/ia-redesign/library-light.png`.
  It was kept (not discarded) and is part of the first commit.
- `bitrig build -destination generic/platform=iOS\ Simulator` succeeded at that
  commit.
- A previous IA redesign had already moved the app to Home / Library / Ask AI;
  `AGENTS.md` still described Library / Projects / Ask AI.

## Current state (end of session 1)

- Branch `feat/intelligence-layer`, tag `backup/pre-intelligence-layer`.
- Implemented: Phase 0 foundation, Phase 1 knowledge core and storage, the
  local half of Phase 2, a compact folder knowledge overview with item detail,
  confirmation, rejection and correction.
- Not implemented: model extraction, Meeting Brief from knowledge, comparison,
  follow-up, Moment, audio citation UI, Decision Ledger page, Open Questions
  page, Person/Timeline/Living Document, Folder Agent, Weekly Intelligence,
  Proactive Recall, Research Watch, Live Context, semantic search, intelligent
  filing, custom vocabulary, smart templates, Universal Inbox, Context Pack,
  Source Freshness.
- Verification: host checks for the rules; iOS build and UI verification are
  recorded in `INTELLIGENCE_VALIDATION.md`. Do not treat this paragraph as the
  build result; read the validation file.

## Key files

- Design: `INTELLIGENCE_PLAN.md`, `INTELLIGENCE_ARCHITECTURE.md`
- Status: `INTELLIGENCE_PROGRESS.md`
- Tests: `INTELLIGENCE_VALIDATION.md`
- Data rules: `App/Knowledge*.swift`, `App/MeetingKnowledgeExtractor.swift`
- Model connection: `App/MemoraModel+Knowledge.swift`
- UI: `App/KnowledgeOverview*.swift`, `KnowledgeItemDetailView.swift`,
  `KnowledgeEvidenceRow.swift`, `KnowledgeCorrectionSheet.swift`
- Home/folder fixes: `App/FolderReferences.swift`, `App/HomeMinutes.swift`,
  `App/MeetingSeriesIdentity.swift`

## How to run the checks

```sh
bash tools/checks/run-knowledge-core-checks.sh
swiftc App/FolderReferences.swift App/LibraryMembership.swift \
  tools/checks/FolderModelStubs.swift tools/checks/FolderReferenceChecks.swift \
  -o /tmp/folder && /tmp/folder
swiftc App/CalendarEventSeries.swift App/MeetingAutoFilingRule.swift \
  App/MeetingSeriesIdentity.swift tools/checks/MeetingSeriesIdentityChecks.swift \
  -o /tmp/series && /tmp/series
swiftc App/HomeMinutes.swift tools/checks/HomeMinutesChecks.swift \
  -o /tmp/home && /tmp/home
bash tools/checks/run-backup-restore-checks.sh
bash tools/checks/run-next-generation-checks.sh
bitrig build -destination generic/platform=iOS\ Simulator
```

The quality runner (`run-quality-checks.sh`) computes a source snapshot before
each suite and refuses to start a suite if a file changes mid-run. Do not edit
while it is running.

## Next tasks, in dependency order

1. Read `INTELLIGENCE_VALIDATION.md` and finish the unrun backup and
   next-generation checks. Fix failures before adding features.
2. Build both iOS Simulator configurations. Capture the new screens in light
   and dark, at large text, and check VoiceOver order.
3. Scope `KnowledgeProjection` by calendar series and show it in
   `RecordingMethodSheet`/`MeetingBriefSection`; no LLM call on open.
4. Add an audio citation row from `KnowledgeEvidence` (meeting, segment id,
   start/end, quote) and reuse the existing playback start path. Refuse a quote
   whose segment no longer exists.
5. Wire `KnowledgeAccessPolicy` into Ask AI context only after its refusal
   message and mixed-privacy behaviour are tested with the existing
   `PersonPrivacyChecks` pattern.
6. Add a strict Level 2 extraction contract (JSON schema, limits, evidence
   validation) and a mock provider test. Keep it disabled until measured.
7. Build the Decision Ledger and Open Questions screens on the existing items
   and events; do not create a second task or person store.
8. Start Folder Agent only after the projection and access policy are exercised
   by the brief and Ask AI; reuse `ResidentAgent`, not a new runtime.

## Open technical issues

- A plain decision has no stable subject key; only summary facts with topics
  support change detection. Improving recall requires a model or a person.
- `KnowledgeStore.load` scans up to 200k rows on a utility task. At 50k items,
  measure the load and consider a manifest/index before adding more rows.
- Jobs are not pruned; a long-lived store keeps one row per revision.
- Ask AI is not connected to knowledge, so no end-to-end question path exists.
- The folder overview computes its projection on each body evaluation. Measure
  at 10k items and cache it if needed.
- The legacy journal data and its archive were not touched.

## Latest commit

See `git log -1 --oneline` on `feat/intelligence-layer`. The progress file lists
the intended commits; trust git over this document if they disagree.

## Development model

OpenCode with DeepSeek V4.1 Flash 1017 through the existing OpenCode Go
connection. No other model was invoked for implementation. The app's own AI
abstraction (DeepSeek / BYOK / registered models / on-device) was not changed.
