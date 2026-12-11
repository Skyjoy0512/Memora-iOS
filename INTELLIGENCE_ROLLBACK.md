# Intelligence Layer — rollback

## Recovery points

| Item | Value |
| --- | --- |
| Backup tag | `backup/pre-intelligence-layer` |
| Baseline commit | `cf65070b03843cd4e299a43cbd4f0c8eee7e97f0` |
| Baseline branch | `feat/ia-redesign` |
| Work branch | `feat/intelligence-layer` |
| Remote | `origin` (Bitrig), `github` (Skyjoy0512/Memora-iOS) |

The tag points at the exact commit the branch started from. It is a local tag;
push it only if a remote recovery point is required.

## Data changes

- New SQLite documents under `memoraKnowledge.v1.*` (item, evidence, event,
  relationship, job). They are additive.
- `Meeting.calendarSeriesID` and the optional fields on
  `MeetingAutoFilingRule` are additive JSON fields. A build without them
  ignores them; it does not rewrite the record until the person edits it.
- `BackupPackage` writes an extra `knowledge.json`. Older builds ignore unknown
  files in the package.
- No table migration, no key rename, no change to the meeting row archive.
- No change to audio, photo or source files.

An older build therefore opens the same store, shows the same records and
ignores the derived rows. Deleting the app and restoring a backup removes them.

## Disable without reverting code

There is no user-facing Feature Flag yet. The layer is visible only when
`knowledgeItems` is non-empty and a folder has a projection. To stop it while
keeping the code:

1. Do not call `knowledgeSourceChanged` (the extraction entry points are in
   `MemoraModel+SummaryGeneration`, `+SummaryHistory`, `+SummaryKnowledge`,
   `+Meetings`).
2. Remove the `KnowledgeOverviewRow` block from `SpaceDetailView` to hide the
   entry point.
3. Existing rows stay on disk and are ignored.

This is a code change, not a supported switch. A real flag is a follow-up.

## Code rollback

```sh
git switch feat/ia-redesign
# or, on the feature branch:
git revert --no-commit <first-bad-commit>..HEAD
```

Do not rewrite `origin`, do not force-push, and do not reset a branch another
person may have pulled.

## Data rollback

1. Export a current backup (it includes knowledge).
2. Use the app's restore from a package made before this branch for the records.
3. Knowledge rows are additive; if they must be removed, the supported path is a
   fresh install or a restore that replaces the store. There is no in-app
   "delete knowledge" action yet.

Never edit the SQLite file by hand on a device that holds the only copy.

## After rollback, verify

- The app opens on Home and the three tabs still work.
- A recording can start, stop and be saved; its summary is readable.
- Deleting a folder keeps its files and moves them to the parent.
- A meeting moved to a folder still appears once.
- Calendar auto-filing for an existing rule still files the next occurrence.
- A backup made before the branch restores.
- No knowledge row is shown; no extraction runs.
