# Intelligence Layer — benchmark

**The app benchmark is still not run.** The only measured numbers are the
host layer timings in `INTELLIGENCE_COMPLETION_VALIDATION.md` (context
selection, projection and meeting diff at 100 / 1,000 / 10,000 items). They do
not measure launch, scrolling, memory, CPU or extraction. This file records the
method; do not copy numbers into a report unless they come from a dated run.

## Method

- Device/simulator, OS, build configuration and data set size must be named for
  every number.
- Warm and cold launches are measured separately.
- Home, Library, folder detail, knowledge overview, item detail, search, person
  and decision-ledger screens are measured after the first frame is stable.
- Extraction timing is measured with a real recording whose summary has already
  completed; the summary path is measured with and without extraction queued.
- SQLite size is the sum of the database, WAL and SHM files.
- No network is used except for the explicitly labelled model evaluation.

## Data sets to create

| Set | Meetings | Sources | Documents | Knowledge items | Folders |
| --- | --- | --- | --- | --- | --- |
| S | 100 | 50 | 20 | 500 | 10 |
| M | 1,000 | 500 | 200 | 5,000 | 40 |
| L | 10,000 | 5,000 | 2,000 | 50,000 | 200 |

Each set includes: a meeting in two folders, a changed decision with four
events, a resolved and reopened question, a deleted original, a restricted and a
general record supporting one item, and two folders with the same title.

## Baseline to record first

| Measurement | Baseline (Phase 0) | After |
| --- | --- | --- |
| Cold launch to first frame | not measured | — |
| Home first frame | not measured | — |
| Home scroll (1,000 records) | not measured | — |
| Library first frame | not measured | — |
| Folder detail first frame | not measured | — |
| Knowledge overview (cached) | — | target 300 ms |
| Item detail from overview | — | not measured |
| Search response | not measured | — |
| SQLite size | not measured | — |
| Memory peak | not measured | — |
| Summary time without extraction | not measured | — |
| Summary time with extraction queued | — | must not add to the visible summary |
| One extraction, local | — | not measured |
| Restore with knowledge | not measured | — |

## Cost

- Local extraction sends nothing and uses no credits; its only cost is CPU and
  SQLite writes. Measure write time per extracted meeting.
- No model extraction exists in this branch. When it is added, record input and
  output tokens, retries and cost per meeting by provider. Report the fixture
  model separately from a real provider.

## Acceptance for this branch

- Home and Library show no LLM call (no network request is made by rendering).
- A folder move performs no extraction (job count unchanged).
- A repeated identical extraction creates no duplicate item.
- A cached knowledge overview returns within 300 ms at set M; if it does not,
  record the measured time and the cause instead of omitting it.
- 10,000 records do not make Home scan the whole archive to draw its first page.

These are targets. Failing one is a result, not a reason to delete the test.
