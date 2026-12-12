# Intelligence Layer — architecture

## Originals and derived data

| Layer | Type | Storage | Authority |
| --- | --- | --- | --- |
| Original | `Meeting` | row archive + `documents` rows | audio, transcript, summary, tasks |
| Original | `ProjectSource` | `memoraProjectSources.v2` | imported text and files |
| Original | `MemoraDocument` | `memoraDocuments` | page body, slides, revisions |
| Original | `MemoraTask` | `memoraTasks` | task state, assignee, due date, reminders |
| Derived | `KnowledgeItem` | `memoraKnowledge.v1.item.<uuid>` | current value, status, review |
| Derived | `KnowledgeEvidence` | `memoraKnowledge.v1.evidence.<uuid>` | source, segment, quote, time, page |
| Derived | `KnowledgeEvent` | `memoraKnowledge.v1.event.<uuid>` | the change history |
| Derived | `KnowledgeRelationship` | `memoraKnowledge.v1.relationship.<uuid>` | related/supersedes/contradicts/resolves |
| Derived | `KnowledgeExtractionJob` | `memoraKnowledge.v1.job.<hash>` | idempotency and retry |
| Derived | layer generation | `memoraKnowledge.v1.generation` | optimistic write check |

No original body is copied into a knowledge row. An item stores the sentence it
asserts, its state and identifiers; the evidence row stores a short excerpt and
the identifiers needed to re-open the original.

### Writes and scopes (completion work)

- A knowledge write acquires `KnowledgeWriteQueue`, plans from the rows it is
  about to publish, commits, then publishes. The SQLite commit checks the
  generation row in the same transaction.
- `KnowledgeScope` is resolved from originals, never from derived rows. Read
  rule: at least one supporting original is in scope. Automatic update rule:
  every supporting original is in scope.
- Level 2 (`KnowledgeLevel2Extractor`) adds semantic claims behind
  `FeatureFlags.isKnowledgeLevel2Enabled`; it uses the same validator and cannot
  confirm a value or close a question.

## Identity and scope

- `KnowledgeItem.subjectKey` is an internal topic identity, not shown.
  - A summary fact with a topic uses `topic:<normalized topic>:<kind>`.
  - A plain decision/open question/fact uses
    `<kind>:<normalized value>`, which never merges two different sentences.
- Extraction compares a new meeting only with items whose sources share a
  folder or its calendar series. A meeting with neither is compared only with
  itself. The reconciler never widens the set it is given.
- `folderIDs` are never stored on an item. A projection derives them from the
  originals, so one record in two folders yields one item, counted once per
  folder view.

## State

`KnowledgeStatus`: active, proposed, unresolved, resolved, superseded,
withdrawn, disputed, archived.
`KnowledgeReviewState`: unreviewed, confirmed, rejected.

They answer different questions: “what is the business state?” and “has the
person looked at this?”. A confirmed value is protected from automatic rewrite;
a rejected one is not offered again unchanged.

Transitions implemented by `KnowledgeReconciler`:

| Input | Existing | Result |
| --- | --- | --- |
| same kind + subjectKey, same value | current | `reaffirmed` event, no new item |
| same kind + subjectKey, new value | current | new item `proposed`, `supersedes` + `contradicts`, event `contradicted`; old stays active |
| new | none | item at candidate status, event `established` / `proposed` |
| decision/fact containing an open question verbatim | unresolved question | question `resolved`, `resolves` relationship |
| open question | resolved question, same value | question reopened, event `reopened` |
| person confirms a proposal | proposal + supersedes | proposal confirmed; old `superseded`, event `updated` |
| person rejects | unreviewed | `rejected`, event `rejected`; same value not re-offered |
| person corrects | any | value replaced, origin `userEdit`, confirmed, event `corrected` |

No automatic path writes `.superseded`, `.resolved` (except the literal
restatement rule) or `.confirmed`.

## Evidence validation

`KnowledgeEvidenceValidator` resolves every field against the stored original:

- the source must exist;
- a segment id must exist in that meeting;
- the quote must occur in the segment (whitespace-insensitive);
- start/end times must lie inside the recording and the segment;
- a page must be within the source's page count;
- the evidence revision must equal the revision extraction consumed.

`KnowledgeEvidenceRule` holds the model-free rules (quote containment, time
range, page) and is checked on the host.

## Revision and invalidation

`KnowledgeSourceRevision` hashes what extraction read:

- meeting: id, summary, notes, decisions, open questions, key points, every
  transcript line, and the active summary's knowledge;
- document: title, markdown, slides, page revisions;
- source: kind, content fingerprint, extracted text reference, page count.

It deliberately excludes folder ids, title changes and `updatedAt`. Therefore a
folder move or rename does not re-extract.

`KnowledgeInvalidation`:

- revision changed → dependent current items become `disputed` with a
  `contradicted` event; they stay readable as history and are not current;
- original deleted → evidence from it is removed; an item supported only by it
  is removed with its events and relationships; an item with other evidence
  keeps the remaining evidence; a person-authored note is kept.

## Persistence and transactions

- `KnowledgeStore` writes one JSON document per row through
  `LocalStore.applyBatch`, which is one SQLite transaction.
- An extraction batch contains new/updated items, new evidence, events,
  relationships and the succeeded job.
- Load is row-by-row; an unreadable row is counted, skipped and left on disk. It
  is never rewritten with an empty value.
- Bounds: 50,000 items, 200,000 scanned rows, 120 candidates per extraction.
- Data protection and backup exclusion are inherited from `LocalStore`.

## Backup

- Full personal backup writes `knowledge.json` beside `manifest.json`, capped at
  64 MB. Older builds ignore the extra file.
- Restore reads it before committing and writes its rows in the same
  transaction as the records, removing any existing knowledge rows first.
- Jobs are not backed up: no extraction resumes from a package.
- `sanitized()` drops unresolved evidence/relationship references and marks an
  unsupported item `disputed`; it does not fabricate support.
- Team share packages do not carry knowledge yet; merging knowledge into a
  shared workspace is not built.

## Permissions

`KnowledgeAccessPolicy.allows` requires every evidence source to permit the
purpose through `RecordAccessPolicy`. A missing original denies. The strictest
source wins, so removing a citation cannot bypass a restriction. `onDeviceAI` is
allowed for any reviewed-and-not-rejected item because nothing leaves the
device. Knowledge is not yet wired into Ask AI, so this policy is a gate that
future callers use, not a permission that is currently exercised in the UI.

## Extraction flow

1. Summary or transcript revision is stored; record becomes readable.
2. `knowledgeSourceChanged(meetingID:)` queues a re-read.
3. `extractKnowledge` re-reads the record, recomputes the revision, refuses if
   it changed, and creates a job for that revision.
4. `MeetingKnowledgeExtractor` builds candidates from decisions, open questions,
   key points and validated summary facts; anything it cannot quote is skipped.
5. The reconciler compares only the scoped items.
6. Evidence is validated again against the revision.
7. One batch commits items/evidence/events/relationships/job.
8. A failure marks the job failed with a category and does not touch the
   record; the summary remains a success.

One extraction runs at a time. Recording, transcription and summary keep their
existing priority; extraction never runs during a recording start.

Records that predate the layer are not swept at launch. `KnowledgeOverviewView`
offers “このフォルダの記録から作成”, which queues only that folder's ready
records through `buildKnowledge(forFolder:)`; it is a person's action, on-device,
with the same job idempotency.

## Migration

- No schema change to the originals except the optional `Meeting.calendarSeriesID`
  and the optional fields on `MeetingAutoFilingRule`. Both decode missing.
- Knowledge keys are namespaced and absent until the first extraction; the app
  starts with an empty layer.
- Backup version stays 3; a package without `knowledge.json` restores normally.

## Deliberate boundaries

- Level 2 (model) extraction is not connected. A structured response path must
  use the same validator and job idempotency before it can be enabled.
- `MeetingSeries` is represented by `calendarSeriesID` on records and by the
  rule identity; a user-declared series without a calendar is not built.
- No graph database, vector store or new cloud service.
