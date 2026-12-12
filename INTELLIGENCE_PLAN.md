# Intelligence Layer — plan

> **Completion work:** `INTELLIGENCE_COMPLETION_PLAN.md` (with progress,
> validation, decisions and handoff) continues this plan on
> `feat/intelligence-completion` and supersedes the "Not implemented" list
> below where the two differ. Read that file first for the current state.

**Product line:** Intelligence, accumulated. 記憶は、知性になる。

Memora moves from “AI minutes” to a personal intelligence workspace: recordings,
transcripts, summaries, documents and sources stay the originals; an
Intelligence Layer derives decisions, open questions, changes and relationships
from them, keeps evidence, and serves the same knowledge to Home briefs, folder
overviews, Ask AI and future agents.

This file is the plan and the boundaries. Verification lives in
`INTELLIGENCE_VALIDATION.md`, status in `INTELLIGENCE_PROGRESS.md`.

## Principles

1. The original store is the only source of truth. Knowledge is derived and
   never copied into a second record store.
2. Every derived claim names its evidence; an identifier, quote or time the
   model invented is refused.
3. Business state (`KnowledgeStatus`) and the person's review
   (`KnowledgeReviewState`) are separate. An automatic pass may propose a
   change; it may not make it current.
4. A confirmed or person-authored value is never silently rewritten.
5. Derived data inherits the strictest privacy of all its originals.
6. Home shows no LLM work; extraction runs after the record is readable, one
   job at a time, and never blocks recording, transcription or summary.
7. Moving a record between folders, renaming it or changing its title does not
   re-extract. A transcript, summary, document body or source replacement does.
8. A deleted original removes the knowledge only it supported. An item with
   other evidence keeps the remaining evidence.

## Architecture

```
Capture (recording, import, source intake)
        ↓
Evidence (Meeting transcript/segments, ProjectSource text, documents)
        ↓
Intelligence engine (local extraction now; validated model extraction later)
        ↓
Knowledge store (KnowledgeItem, Event, Evidence, Relationship, Job)
        ↓
Projection (folder overview, decision ledger, brief, person context)
        ↓
Home / Library / Ask AI / Agents / Artifacts
```

`Meeting`, `ProjectSource`, `MemoraDocument`, `MemoraTask` and `Person` remain
the originals. The layer adds no second copy of a transcript or a page.

## Implemented in this branch

- **Phase 0**
  - Current IA written into `AGENTS.md`: Home / Library / Ask AI, folder detail
    Files / Chat / Artifacts, tasks in Library, folder delete rules.
  - One folder-removal rule for records, documents and sources
    (`FolderReferences`): delete the folder, keep the files, hand them to the
    parent, keep every other reference, fall back to unfiled only when there is
    nowhere else.
  - Auto-filing identity (`MeetingSeriesIdentity`): external identifier plus
    calendar, title key and recurrence; a changed identifier is a candidate,
    duplicates are ambiguous, one-off events do not create a rule; the series
    identifier is stored on new records.
  - Home history page (`HomeMinutes`): recent first, bounded past, explicit
    “show more”, full scan only while searching; the sorted archive is cached
    until the records change.
- **Phase 1**
  - `KnowledgeItem`, `KnowledgeEvent`, `KnowledgeEvidence`,
    `KnowledgeRelationship`, `KnowledgeExtractionJob`, `KnowledgeProjection`.
  - Row-per-record SQLite storage (`KnowledgeStore`), one transaction per
    extraction, 50k item bound, corrupt rows left untouched.
  - Evidence validation against the stored original and revision.
  - Permissions composed from every original (`KnowledgeAccessPolicy`).
  - Stable SHA-256 revisions, idempotent jobs by
    (source, revision, extraction version).
  - Backup/restore of items, events, evidence and relationships in the same
    transaction as the records, in a separate `knowledge.json`; no jobs.
- **Phase 2 (local half)**
  - `MeetingKnowledgeExtractor`: decisions, open questions, key points and the
    validated `SummaryKnowledge` facts, each bound to a real transcript segment
    or a sentence that occurs in the record. When a record has no structured
    lists, the lists are read from its summary with the existing
    `SummaryResponseParser`.
  - `KnowledgeReconciler`: reaffirm, propose-a-change (never auto-replace),
    resolve an open question only when a later statement literally contains it,
    reopen a resolved question, confirm/reject/correct, remember a rejection.
  - `KnowledgeInvalidation`: a changed revision marks dependent items disputed;
    a deleted original removes only what it alone supported.
  - A folder can build knowledge from its existing records on an explicit tap
    (`buildKnowledge(forFolder:)`), including rebuilding after the extraction
    version changes — no launch-time sweep.
  - The meeting brief adds the current decisions and open questions the layer
    holds for the same series, without repeating the last meeting's lines and
    without an LLM call.
  - Audio citation: an evidence row with a still-valid segment and a playable
    recording opens the record at that segment's current time; a stale quote or
    missing audio leaves the text only.
  - Decision ledger and open-question ledger: the folder knowledge screen opens
    a history for each kind, keeping the current value, change proposals and
    superseded/withdrawn/resolved values apart. Rejected candidates are omitted.

## Not implemented / deferred

These are deliberately absent rather than half-wired:

- Model-based (Level 2) extraction now exists behind
  `FeatureFlags.isKnowledgeLevel2Enabled` (default off); it has not been run
  against a real model. See `INTELLIGENCE_COMPLETION_PROGRESS.md`.
- Conflict review UI, Living Document, Folder Agent, Proactive Recall, Weekly
  Intelligence and Context Pack have since been built to the extent recorded in
  the completion documents. Research Watch, semantic search, Live Context and
  team knowledge remain absent.
- MeetingSeries entity beyond the calendar identity on records and rules.
- Team workspace knowledge: extraction refuses a team workspace; no merge.
- Real-calendar validation of auto-filing; only fixed identity fixtures.

## Dependencies

- Phase 2 model extraction depends on a provider abstraction that returns a
  strict schema and on `KnowledgeEvidenceValidator`. Until that is reviewed,
  the local path stays the only producer.
- Folder overview (Phase 4) depends on `KnowledgeProjection` and on the folder
  membership of the originals, which already exists.
- Brief knowledge depends on the same projection scoped by a calendar series.
- Living Document depends on stable document revisions and a proposal record;
  `MemoraDocument.contentRevision` and `DocumentPageRevision` are the base.

## Completion conditions for the layer

- A meeting's decision/open-question appears once, with evidence, after the
  summary is stored; a second identical extraction creates no duplicate.
- A changed value appears as a proposal and the old value stays current until
  confirmed.
- Deleting the source deletes only its knowledge; a shared item survives with
  the remaining evidence.
- A folder move produces no extraction and no knowledge change.
- A restored backup keeps items, evidence, state and confirmation; no job or
  external permission resumes.
- Permission composition refuses a mixed-privacy item for cloud purposes.
- Host checks and both iOS Simulator configurations build and pass.

## Risks

- Local extraction cannot infer subject identity for a plain decision sentence;
  only summary facts with a topic share a subject key. Without that, a changed
  decision becomes a new item rather than a proposal. This is a deliberate
  correctness-over-recall choice, not a bug.
- The reconciler resolves a question only on a literal restatement; a genuine
  answer phrased differently stays unresolved until a model or the person
  connects it.
- Knowledge rows are loaded after launch; a screen that reads them before the
  load sees an empty layer rather than blocking.
- A backup carries the knowledge file; a package without it restores the
  records and re-extracts later.
