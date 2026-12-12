# Intelligence Layer completion — report

Date: 2026-12-12

## 1. Commits

| Point | Commit |
| --- | --- |
| Start (monochrome + Intelligence Layer) | `b62e8dcd` |
| Phase 1: durable jobs and serialized writes | `fa93df34` |
| Phase 2/3: semantic extraction and answers | `aa6d72c5` |
| Phase 4/5: briefs, documents, people | `6e112b86` |
| Diff fix and simulator screens | `a6eda4bf` |
| Layer scale check | `d6d7876a` |
| Earlier notes updated | `003395e4` |
| Folder scope bounded + suite result | `fdd551a5` |
| This report | the last commit on the branch |

Branch: `feat/intelligence-completion`, based on
`design/monochrome-identity`/`b62e8dcd`. Recovery: tag and branch
`backup/pre-intelligence-completion`.

## 2. Implemented

**Phase 1 — technical debt**

- Every job state is durable (`pending`, `running`, `failed`, `skipped`,
  `cancelled`, `succeeded`); the running state is saved before work, the success
  state in the same transaction as its rows.
- One lease value for resume and start; retry limit; a deleted record cancels
  its request; jobs for old revisions never run; old history is pruned.
- One serial knowledge write queue plus a stored generation checked inside the
  SQLite transaction; a stale writer is refused.
- A person's confirmed value is never rewritten by an automatic pass.
- Explicit scopes (global, folder, series, source, person) resolved from
  originals; reading needs one supporting original, updating needs all of them.
- Fail-closed evidence resolution: one missing citation denies an external
  purpose; workspace is part of the policy; permission is checked again on the
  exact items before a request.
- Extraction work runs off the main actor, the record text is normalised once,
  folder reads use an index, the store is bounded and reports truncation, and a
  read failure is shown instead of an empty layer.
- Imported sources now produce knowledge: a PDF, document or note summary's
  facts are bound to the page they quote; a note's own explicit lists are read;
  a web page or video can add facts and risks but never a project decision.

**Phase 2 — Level 2**

- A strict claim schema, a bounded prompt, a semantic parser and the same
  evidence validator as the local pass.
- Locally derived subject identity; the model cannot supply a key, confirm a
  value, close a question, use an unknown person or invent a segment.
- Change proposals carry the previous value and the reason; ambiguity is not
  merged; a named question resolves only on an exact previous value.
- One call per extraction, 20 per launch, 24k input, 4k output, 40 claims, and
  usage recorded on the job. Behind a flag (off).

**Phase 3 — Ask AI**

- A bounded knowledge block with current decisions, proposals, open questions,
  risks and changes, ranked by the question, numbered with the same `【資料n】`
  as the records, and re-checked before the request.
- `read_knowledge` agent tool with scope, purpose, citations and history.

**Phase 4/5 — knowledge experience**

- `前回からの変化` on a record, built from the event timeline; repeated values
  are not new; carried, resolved and newly open questions are distinguished.
- Rejected candidates are kept out of the ledger and out of automatic offers,
  but a separate audit section and a `restoreRejected` action let the person put
  one back without losing its value or history.
- The pre-meeting brief adds changes since the last record and excludes
  proposals from effective decisions.
- Current situation, handover and weekly documents saved as new
  `MemoraDocument`s; nothing edited is overwritten.
- Person details show knowledge from attended meetings separately from lines
  actually said, with a certain speaker only.

**Phase 6/7 — autonomy and advanced workspace**

- A resident agent can be bound to a folder. The フォルダの番人 preset requires
  one, and a per-message policy limits its records, sources, tasks and knowledge
  to that folder subtree.
- The empty Ask AI screen offers "決定の変更を確認する" while a proposal or a
  recent change exists. It stages a draft and never sends by itself.
- Research Watch lets the person store explicit web topics and check them on a
  tap; the diff is by URL, and no search runs on a schedule.
- An imported source gets up to two folder suggestions from shared content
  words, with the words shown. Tapping moves an unfiled source or adds a
  reference; nothing is filed automatically.
- Ask AI, meeting briefs, generated documents and the folder agent read one
  context pack, built from the scope and the layer revision; an item, change or
  evidence row outside the scope never enters it, and a stale pack is refused.
- Project chat keeps FTS5/BM25 but adds a subject the question names in the
  folder's knowledge to retrieval, and uses freshness, page/time evidence and
  knowledge support to order equal-scoring chunks. The lexical score stays
  primary; there is no embedding model.
- The knowledge write queue is host-checked for non-overlap, early-return
  release, no lost read-modify-write and failure isolation.
- Weekly review preparation is invoked again at launch and on a day change; it
  had been defined but never called.

## 3. Existing bugs fixed

- A job failure vanished after relaunch; only success was stored.
- A review could be overwritten by an extraction planned earlier.
- `knowledgeScope` widened through shared sources.
- A missing evidence row was dropped and the item allowed on the remaining
  citations.
- A reaffirmed decision looked new in the diff because its evidence moved.
- The diff printed the same sentence twice when subject and value matched.
- The agent tool schema and `PersonMemory` had taken fixture-breaking
  dependencies on knowledge enums.
- A summary list line and the same structured fact produced two knowledge items
  under different keys; the extractor now keeps one per kind and value with the
  topic identity.
- A stored revision was not stable across launches: the summary knowledge was
  hashed through a `JSONEncoder` whose key order changes between processes, so a
  job could fail as `sourceChanged` after a restart. The revision now sorts
  keys, and a two-process check guards it.
- Starting a new chat cleared a still-running resident's folder policy, which
  would have let the rest of that run read outside the folder. Running resident
  policies are now preserved until the run ends.
- The PDF partition fixture expected a pre-store source with no visibility;
  the store correctly makes a project source project-only. Repaired.

## 4. Main files

New: `KnowledgeScope`, `KnowledgeScopeBuilder`, `KnowledgeWriteQueue`,
`KnowledgeContext`, `KnowledgeClaimSchema`, `KnowledgeLevel2Extractor`,
`KnowledgeLevel2Usage`, `MeetingKnowledgeSource`, `MeetingKnowledgeDiff`,
`MeetingKnowledgeDiffSection`, `LivingDocumentBuilder`,
`MemoraModel+PersonKnowledge`, `MemoraModel+KnowledgeExtraction`,
`ProjectSourceKnowledgeExtractor`, `SummaryKnowledgeMapping`,
`SummarySourceSegmentID`, `KnowledgeWork`.

Changed: `KnowledgeStore`, `KnowledgeExtractionJob`, `KnowledgeAccessPolicy`,
`KnowledgeEvidence`, `KnowledgeEvidenceValidator`, `KnowledgeReconciler`,
`KnowledgeProjection`, `KnowledgeInvalidation`, `KnowledgeSourceRevision`,
`MeetingKnowledgeExtractor`, `MemoraModel+Knowledge`, `MemoraModel+AI`,
`MemoraModel+Brief`, `MemoraModel+People`, `MemoraModel+Workspace`,
`MemoraModel+AgentTools`, `MemoraModel+AutomaticRecordTools`, `AgentTool`,
`MeetingDetailView`, `MeetingBrief`, `MeetingBriefSection`, `PersonMemory`,
`PersonDetailView`, `PersonSupplementarySections`, `KnowledgeOverviewView`,
`FeatureFlags`, `KnowledgeLayer`.

Checks: `KnowledgeStoreChecks`, `KnowledgeContextChecks`, `KnowledgeDiffChecks`,
`LivingDocumentChecks`, `KnowledgeLevel2Checks`, `KnowledgeScaleChecks`,
`ProjectSourceKnowledgeChecks`, `SourceEvidenceValidationChecks`,
`IntelligenceScreenFixture`, plus fixtures.

## 5. Architecture changes

- The layer now has a write generation and one serial writer; plan, commit and
  publish are one turn.
- Scope is a first-class value with a read rule and an update rule.
- Knowledge has a second producer (Level 2) behind a flag, sharing the validator
  and the reconciler.
- Ask AI receives knowledge through the existing context builder and citation
  numbering rather than a parallel prompt path.
- Generated documents are new documents; there is no in-place regeneration.

## 6. Tests actually run

- `run-knowledge-core-checks.sh`: **passed** (core rules, context, diff, living
  document, scale at 100/1,000/10,000, audio citation, Level 2).
- `run-knowledge-store-checks.sh`: **passed** (real SQLite; job states,
  atomic success, stale generation, corrupt row, pruning, restore rows).
- `run-backup-restore-checks.sh`: **passed** (knowledge round trip included;
  the check now compiles the Level 2 usage type too).
- `run-next-generation-checks.sh`: **passed with exit 0**. The formerly
  reported `LibraryVisibility` "flake" was a real missing file in
  `run-artifact-checks.sh`; it is fixed. `run-pdf-partition-checks.sh` and the
  provenance variants also pass.
- Debug and Release iOS Simulator builds: **passed**.
- Simulator: folder knowledge row and meeting diff (light, dark,
  accessibility-medium) captured and inspected; a pending source job resumed
  at launch, extracted, and showed `意思決定1件・確認候補2件` in its folder.

Not run: a real recording/transcription, a real model, a real calendar, a
device, VoiceOver, Japanese IME, a narrow iPhone.

## 7. Performance

Measured on the host, optimised build, derived items only:

| Items | Context | Projection | Diff |
| --- | --- | --- | --- |
| 100 | 0.72 ms | 0.07 ms | 0.62 ms |
| 1,000 | 6.70 ms | 0.58 ms | 1.07 ms |
| 10,000 | 69.67 ms | 6.03 ms | 38.70 ms |

No before/after app measurement, no launch, scroll, memory, CPU, SQLite size or
extraction timing. The logical improvements (off-main work, one normalisation,
folder index, bounded store) are not quantified as app speed-up.

## 8. AI quality

A fixed deterministic set (`tools/checks/fixtures/knowledge-evaluation.json`)
measures the local extractor and source extractor. Latest run: precision 1.0,
recall 1.0, evidence 1.0, proposals 1/1, duplicates 0, overwrites 0, scope
leaks 0, unauthorised sends 0, 0 model calls, 3.6–8.9 ms for the set on the host.
This is not a model evaluation: Level 2 is off and no network was used, so
there is no precision, recall, token or latency figure for a model.

Fabricated evidence, unauthorised sends and silent overwrites have **zero
tolerance** enforced by tests:

- fabricated evidence: every claim without a resolvable quote is dropped;
- unauthorised send: fail-closed policy and a pre-request re-check;
- silent overwrite: a confirmed value is not rewritten.

These are construction and host-check guarantees, not a model score.

## 9. Screenshots

- `intelligence/completion-folder.png`
- `intelligence/completion-meeting-diff.png`
- `intelligence/completion-meeting-diff-dark.png`
- `intelligence/completion-meeting-diff-large-text.png`
- `intelligence/completion-source-knowledge.png`

Fixture data (two records, real local extractor) was removed from the simulator
after capture; the app is back to its empty state.

## 10. Remaining issues

- Level 2 is off and unmeasured against a real model.
- Source extraction needs a stored source summary or a note's explicit lists;
  a PDF without a summary yields nothing rather than guessing. YouTube media
  time is not carried as evidence (page only), and Level 2 for sources is off.
- A truly shared item is read-only in both folders, so a change may need a
  confirmation once per folder.
- Scheduled Weekly Intelligence and Live Context are not built; the weekly
  living document and weekly review remain on demand or launch-prepared.
- Artifacts do not query knowledge while composing.
- The full combined quality suite passes; the former "flake" was a missing
  compile-list entry, not a compiler race.

## 11. Needs a device

- EventKit series identity across a re-sync and two calendars.
- A real cloud model run for Level 2 (tokens, precision, latency).
- A long recording with extraction queued (CPU, thermal, battery).
- Backup/restore of a real container, then relaunch.
- VoiceOver, Japanese IME, large Dynamic Type beyond the medium capture.

## 12. Rollback

- Whole branch: `git reset --hard backup/pre-intelligence-completion`.
- Level 2: keep `FeatureFlags.isKnowledgeLevel2Enabled = false` (default).
- Ask AI: remove the `appendKnowledgeContext` call in
  `MemoraModel+AI.answer` and the `readKnowledge` tool case.
- Documents: `saveLivingDocument` only adds documents; delete them in the app.
- Jobs: revert the two check scripts and the knowledge files listed in section 4.

A backup package written before this work restores normally; a package written
after it carries no jobs and resumes nothing.

## 13. Branch and push

`feat/intelligence-completion` is based on `b62e8dcd`. `origin` points at the
Bitrig git host. The branch is pushed after the final commit; `main` is not
merged. No App Store or billing change.

## 14. Resume

1. `git checkout feat/intelligence-completion && git status --short`.
2. `bash tools/checks/run-knowledge-core-checks.sh` and
   `run-knowledge-store-checks.sh`.
3. Read `INTELLIGENCE_COMPLETION_PROGRESS.md`, `..._DECISIONS.md`,
   `..._HANDOFF.md`.
4. Next safe unit: Phase 2.6 source extraction (see the handoff for the exact
   seams). Do not enable Level 2 without a real-model evaluation.
