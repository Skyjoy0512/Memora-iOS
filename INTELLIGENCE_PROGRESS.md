# Intelligence Layer — progress

> **Current state:** `INTELLIGENCE_COMPLETION_PROGRESS.md` on
> `feat/intelligence-completion` is the live table. The table below records the
> first session and is kept for history; where they differ, the completion file
> is correct.

Updated: 2026-12-12 (session 1)

## Session 2 — state separation and evidence (2026-12-13)

- `KnowledgeItem` now exposes `isEffectiveDecision`, `isOpenQuestion`,
  `isProposal` and `needsReview`; the broad `isCurrent` remains the readability
  rule.
- `KnowledgeProjection` counts only an effective decision as a decision and
  counts proposals as review candidates.
- Meeting Brief, knowledge context, living documents and artifact context label
  a proposal and a disputed value separately; a proposal is no longer rendered
  as a decision.
- Confirming a proposal that a newer effective value has overtaken closes the
  old proposal as withdrawn and leaves the newer value untouched.
- A reaffirmation at another meeting keeps the earlier meeting's evidence, so a
  restricted source cannot be dropped from the privacy set; evidence from the
  same source is replaced with the new revision.
- The privacy gate remains fail-closed: a missing evidence row, missing
  original, or disallowed privacy denies an external purpose.

Verified by `KnowledgeCoreChecks`, `KnowledgeContextChecks`,
`LivingDocumentChecks` and the completion suite. No real model, calendar,
recording or device run.

## Current state

| Phase | Task | State |
| --- | --- | --- |
| 0 | 0.1 Bring `AGENTS.md` and design notes to Home / Library / Ask AI | Verified (inspection) |
| 0 | 0.2 One folder-removal rule for meeting, document and source | Verified (host check) |
| 0 | 0.3 Auto-filing identity, duplicates and identifier changes | Verified (host check); real calendar Not Verified |
| 0 | 0.4 Home history page and cached order | Verified (host check); timing Not Measured |
| 0 | 0.5 Knowledge invalidation on revision change | Verified (host check); Ask AI gate Not Wired |
| 0 | 0.6 Navigation checks migrated to Home / Library / Ask AI | Verified (host check); UI E2E Not Run |
| 1 | Knowledge models, evidence, events, relationships, jobs | Implemented |
| 1 | Row-per-record SQLite store and batch commit | Implemented |
| 1 | Evidence validation against originals and revisions | Implemented / Verified |
| 1 | Permission composition | Implemented / Verified |
| 1 | Idempotent extraction jobs and retry limits | Implemented / Verified |
| 1 | Backup/restore of knowledge (no jobs, no auto-resume) | Verified (host package round trip) |
| 1 | Folder knowledge overview UI | Implemented / build verified; visual review pending |
| 2 | Local extraction from summary, decisions, questions, points | Implemented / Verified |
| 2 | Reconcile, propose, resolve, reopen, confirm, reject, correct | Implemented / Verified |
| 2 | Model (Level 2) extraction with strict schema | Not Started |
| 2 | Conflict review UI | Not Started |
| 3 | Meeting Brief | Already existed before this work |
| 3 | Brief from knowledge | Verified by build |
| 3 | Audio citation from evidence to the record position | Verified (host check + Debug/Release builds) |
| 3 | Comparison, follow-up, Moment | Not Started |
| 4 | Decision Ledger / Open Questions history from the folder | Implemented / host-checked |
| 4 | Person context, cross-folder timeline | Not Started |
| 4 | Living Document, Onboarding Brief | Not Started |
| 5 | Folder Agent, Weekly Intelligence, Proactive Recall, Research Watch | Not Started |
| 6 | Live Context, connections, semantic search, filing, templates, inbox, pack, freshness | Not Started |
| 7 | Integration E2E, AI evaluation, performance, accessibility sweep | Not Started |

## Changed files (this session)

Phase 0:

- `AGENTS.md`
- `App/FolderReferences.swift` (new), `App/MemoraModel+Folders.swift`,
  `App/MemoraModel+FolderMembership.swift`, `App/MemoraModel+ProjectSourceMutations.swift`,
  `App/ProjectSource.swift`
- `App/MeetingSeriesIdentity.swift` (new), `App/MeetingAutoFilingRule.swift`,
  `App/MemoraModel+AutoFiling.swift`, `App/MemoraModel+Brief.swift`,
  `App/CalendarEventSeries.swift` (new), `App/CalendarService.swift`,
  `App/Meeting.swift`, `App/MemoraModel+Capture.swift`,
  `App/MemoraModel+RecordingFinalization.swift`, `App/RecordingMethodSheet.swift`
- `App/HomeMinutes.swift` (new), `App/HomeView.swift`, `App/MemoraModel.swift`,
  `App/MemoraModel+Meetings.swift`

Intelligence Layer:

- `App/KnowledgeKind.swift`, `KnowledgeStatus.swift`, `KnowledgeOrigin.swift`,
  `KnowledgeReviewState.swift`, `KnowledgeSourceType.swift`, `KnowledgeLayer.swift`,
  `KnowledgeHash.swift`, `KnowledgeEvidence.swift`, `KnowledgeItem.swift`,
  `KnowledgeEvent.swift`, `KnowledgeRelationship.swift`, `KnowledgeCandidate.swift`,
  `KnowledgeSnapshot.swift`, `KnowledgeExtractionJob.swift`, `KnowledgeProjection.swift`,
  `KnowledgeStore.swift`, `KnowledgeAccessPolicy.swift`, `KnowledgeEvidenceValidator.swift`,
  `KnowledgeSourceRevision.swift`, `KnowledgeReconciler.swift`,
  `KnowledgeInvalidation.swift`, `MeetingKnowledgeExtractor.swift`
- `App/MemoraModel+Knowledge.swift`
- `App/KnowledgeOverviewRow.swift`, `KnowledgeOverviewView.swift`,
  `KnowledgeItemDetailView.swift`, `KnowledgeEvidenceRow.swift`,
  `KnowledgeCorrectionSheet.swift`, `SpaceDetailView.swift`
- `App/MemoraModel+SummaryGeneration.swift`, `MemoraModel+SummaryHistory.swift`,
  `MemoraModel+SummaryKnowledge.swift`, `MemoraModel+Trash.swift`
- `App/BackupPackage.swift`, `App/BackupRestoreTransaction.swift`,
  `App/MemoraModel+Backup.swift`

Checks:

- `tools/checks/FolderReferenceChecks.swift`, `FolderModelStubs.swift`
- `tools/checks/MeetingSeriesIdentityChecks.swift`
- `tools/checks/HomeMinutesChecks.swift`
- `tools/checks/KnowledgeCoreChecks.swift`, `run-knowledge-core-checks.sh`
- `tools/checks/MeetingKnowledgeExtractorChecks.swift`, `MeetingKnowledgeStubs.swift`
- `tools/checks/BackupRestoreChecks.swift` (knowledge round trip)
- `tools/checks/run-next-generation-checks.sh`

## Tests

See `INTELLIGENCE_VALIDATION.md`. Summary at the time of writing:

- Host: folder references, series identity, Home grouping, knowledge core,
  extractor, backup knowledge round trip: **passed**.
- iOS Simulator Debug build: **passed** with the knowledge UI; a final build
  after the last behaviour fixes is recorded in validation.
- Next-generation suite: **components pass**. The artifact lifecycle,
  company reexport, company preview, ask-ai plugin, company presentation,
  document artifact, provenance and branch integration checks pass when run
  individually. A combined run is being repeated; an earlier combined run
  stopped on a toolchain compile flake in the provenance step that passed
  alone immediately afterwards. The artifact lifecycle failure itself was a
  real prepared/stored visibility mismatch and is fixed.
- Release build, UI E2E, real LLM, real calendar, device: **not run**.

## Known issues / limitations

- Local extraction cannot identify a plain decision's subject, so a changed
  sentence without summary topics becomes a new item, not a change proposal.
- Level 2 extraction is absent; `KnowledgeEvidenceValidator` and job plumbing
  are ready for it.
- The knowledge overview and item detail are new and not yet UI-verified.
- Knowledge is not yet read by Ask AI, Meeting Brief, Person context or agents.
- Team workspace extraction is refused by design.
- A backup restores knowledge, but a package without `knowledge.json` has none;
  re-extraction is not scheduled automatically after restore.

## Next work (in order)

1. Run the knowledge backup/restore host check and the next-generation suite;
   fix anything it finds.
2. Build Debug and Release for iOS Simulator; capture screenshots of the folder
   overview, item detail and correction sheet in light/dark at large text.
3. Wire `KnowledgeProjection` into the Meeting Brief (same series) without an
   LLM call, and add the audio citation row using the stored evidence time.
4. Add the strict Level 2 extraction contract and a mock-LLM test; keep it off
   until its precision is measured.
5. Build the Decision Ledger and Open Questions views on the existing item,
   event and relationship data.
6. Only then start Folder Agent on top of `ResidentAgent`.

## Commit series (this session)

| Commit | Unit |
| --- | --- |
| `4d89a06` | Update the Library preview capture |
| `5cbb9c1` | Align development guidance with the current structure |
| `7691983` | Add evidence-backed knowledge storage |
| `e3305ee` | Extract meeting knowledge after the summary |
| `c66d057` | Show a folder's knowledge and let the person review it |
| `a25a950` | Keep every file when a folder is deleted |
| `2f93b1d` | Recognise a recurring meeting by its whole identity |
| `0bba86c` | Bound Home's history page |
| `e0f51a6` | Run the new foundation checks with the quality suite |
| `e41e5c2` | Document the Intelligence Layer and its boundaries |
| `e1761d8` | Read current knowledge into the meeting brief |
| `07d6e1f` | Record the brief integration and folder build action |
| `db0a671` | Protect proposals and refresh evidence on reaffirmation |
| `38a39e1` | Keep host checks aligned with the current app |
| `c91af6d` | Record the final build and partial quality-suite result |
| `be969b8` | Keep the knowledge entry reachable and safe to read |
| `f2986e2` | Match a prepared artifact with the document that is stored |
| `1b39c2f` | Use the stored document form in artifact checks |
| `f7cb833` | Connect knowledge evidence to the recording position |
| `e6a37a0` | Add decision and open-question history ledgers |
| `1ca3c03` | Extract knowledge from a summary-only record and verify the screens |

`origin/feat/intelligence-layer` and `github/feat/intelligence-layer` both
point at `1ca3c03` when this table was written. The recovery tag is
`backup/pre-intelligence-layer` at `cf65070b`.

## Resume

- Branch: `feat/intelligence-layer`
- Backup tag: `backup/pre-intelligence-layer`
- Baseline commit: `cf65070b`
- Run `bash tools/checks/run-knowledge-core-checks.sh` first; it compiles the
  layer without the app.
- `bash tools/checks/run-next-generation-checks.sh` includes the new checks.
- Build with `bitrig build -destination generic/platform=iOS\ Simulator`.
