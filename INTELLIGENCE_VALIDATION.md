# Intelligence Layer — validation

Environment for every result below unless stated otherwise:

- macOS 27.2 (26B123), Xcode with the iOS 27.2 SDK
- Project deployment target iOS 26.0, iPhone app
- Host checks: `swiftc` command-line binaries on this Mac
- iOS builds: `bitrig build`, no real device attached
- Date: 2026-12-12

A build or a host check proves only what it names. Nothing here is a claim
about a real calendar, a real model, a real recording session or a device.

## Session 2 — UI fidelity and P0 knowledge rules (2026-12-13)

Branch `feat/figma-fidelity` from `68d55d08` (the review commit `79d389b7` is
an ancestor). Baseline next-generation suite: exit 0.

### State separation

`KnowledgeCoreChecks` **passed**: a proposal is not counted as a decision, a
disputed value is not offered as a confirmed decision, and a stale proposal is
closed as withdrawn while the newer value remains unchanged.
`KnowledgeContextChecks` **passed** for proposal vs disputed roles.
`LivingDocumentChecks` **passed**: generated documents put a proposal only in
the proposal section and a disputed item only in the review section.

### Evidence and privacy

`KnowledgeCoreChecks` **passed**: a reaffirmation at a second meeting keeps both
evidence rows and both sources, while evidence from the re-read source is
replaced. The existing access-policy checks still refuse an external purpose
when one cited source is restricted or one evidence row is missing.

### UI

The Figma Work_v2 screens are implemented in `AuthView`, `FileSidebarView`,
`HomeView`/`UpcomingEventsRow`, `CalendarConnectionSheet`, `CaptureSessionView`
and `MemoraSplashView`. See `UI_VISUAL_VALIDATION.md` for captures and measured
differences. Host checks: `SplashTimelineChecks` passed; design-refresh checks
passed.

### Builds

Debug iOS Simulator: **passed**. Release and the full suite are recorded in the
final delivery section.

## Baseline (before changes)

| Check | Command | Result |
| --- | --- | --- |
| Debug build | `bitrig build -destination generic/platform=iOS\ Simulator` | **succeeded** at `cf65070b` |
| Full quality suite | not run in this session | Not Run |
| UI E2E | not run in this session | Not Run |

## Phase 0

### Folder removal

```sh
swiftc App/FolderReferences.swift App/LibraryMembership.swift \
  tools/checks/FolderModelStubs.swift tools/checks/FolderReferenceChecks.swift \
  -o /tmp/folder-references && /tmp/folder-references
```

**Passed.** Covers parent fallback, promotion of another reference, no
duplicate reference, unfiled only when nothing remains, the project-only
visibility rule, and the same rule for meetings, documents and sources.

### Calendar series identity

```sh
swiftc App/CalendarEventSeries.swift App/MeetingAutoFilingRule.swift \
  App/MeetingSeriesIdentity.swift tools/checks/MeetingSeriesIdentityChecks.swift \
  -o /tmp/meeting-series && /tmp/meeting-series
```

**Passed.** Covers exact series, a rule from another calendar, duplicate rules
in different folders (ambiguous), identifier change as a candidate, recurrence
change as a different series, one-off events without a fingerprint, title-key
normalisation, legacy decoding.

**Not verified:** real EventKit identifiers, a calendar re-sync, or two live
calendars with the same meeting title. These need a device and a real account.

### Home history page

```sh
swiftc App/HomeMinutes.swift tools/checks/HomeMinutesChecks.swift \
  -o /tmp/home-minutes && /tmp/home-minutes
```

**Passed.** Recent first, bounded past page, “more” signal, full scan when
searching, empty input, weekly boundary.

**Not measured:** render or scroll timing with 100 / 1,000 / 10,000 records.

### Navigation contracts

`tools/checks/RootNavigationChecks.swift` still asserted the old
Library / Projects / Ask AI tabs and did not compile. It now asserts
Home / Library / Ask AI, the legacy identifiers (`files`/`library` → Library,
`projects` → Library, `journal`/`tasks` → Home, unknown/empty → Home), isolated
Home and Library stacks, capture destinations, search coverage and AI scopes.

```sh
swiftc Shared/MemoraIcon.swift App/RootTab.swift App/RootNavigation.swift \
  App/LibraryRoute.swift App/AIQueryScope.swift App/MemoraArtwork.swift \
  tools/checks/RootNavigationChecks.swift -o /tmp/navigation && /tmp/navigation
```

**Passed.** This is a host navigation contract, not a UI E2E; no tab was tapped
on a simulator.

## Intelligence Layer

### Core rules

```sh
bash tools/checks/run-knowledge-core-checks.sh
```

**Passed.** Covers:

- quote containment and whitespace handling; short quotes refused;
  paraphrase refused;
- time range inside a recording and a segment; page bounds; malformed evidence;
- an extracted item without evidence refused; a person's own note allowed;
  length and duplicate-id bounds;
- snapshot repair: missing evidence marks `disputed`, unsupported events and
  orphan relationships dropped, duplicate jobs resolved to the newest;
- first extraction creates an active item and an `established` event;
- a repeated value is `reaffirmed` without a new item;
- a changed value becomes a `proposed` item with `supersedes`/`contradicts`
  while the old item stays active;
- confirming the proposal supersedes the old item;
- rejecting a candidate remembers the rejection and does not re-offer it
  unchanged; a different value is still allowed;
- a person's correction is protected from a later automatic rewrite;
- a literal restatement resolves an open question; the same question reopens it;
  an unrelated decision does not;
- projection counts a shared item once, excludes rejected/historical items,
  and counts only recent events;
- a changed revision marks dependent items `disputed`; a deletion removes only
  single-source items and keeps remaining evidence;
- permission composition denies a mixed-privacy item for cloud purposes,
  denies missing privacy, allows on-device reading, and refuses a rejected item;
- job keys are stable, a running job recovers after its lease, a succeeded job
  never runs again, and failures stop at the retry limit.

### Local extraction

```sh
bash tools/checks/run-knowledge-core-checks.sh   # also compiles the extractor check
```

**Passed.** Covers decisions, open questions and key points from a record;
summary facts bound to their real segment with audio start/end; topic-based
subject keys; a quote that is not in the source refused; an action not turned
into knowledge (tasks remain the task list); an empty record producing nothing;
duplicate lines producing one candidate; a summary sentence used as evidence
only when it is in the record.

### Backup round trip

```sh
bash tools/checks/run-backup-restore-checks.sh
```

**Passed.** The check writes a package with one confirmed knowledge item and
its evidence, reads it back with `BackupPackage.readKnowledge`, and asserts the
confirmed review state survives. The same run verifies the existing record,
media, legacy and rollback paths.

**Not covered by this check:** the model-level restore of a real app container,
and a backup made before this branch (no `knowledge.json`). A restore that
includes knowledge was not exercised in the simulator.

### Next-generation suite

```sh
bash tools/checks/run-next-generation-checks.sh
```

**Components pass; the single combined run is not a reliable pass yet.** The
suite includes the folder, series, Home, knowledge, navigation, project-source,
search, Office, cloud, agent, MCP, Gmail, Notion and integration checks. The
artifact lifecycle, company reexport, company preview, ask-ai plugin, company
presentation, document artifact, both provenance variants and branch
integration now pass when run individually; `FolderReferenceChecks`,
`MeetingSeriesIdentityChecks`, `KnowledgeCoreChecks`,
`MeetingKnowledgeExtractorChecks`, `KnowledgeAudioCitationChecks`,
`HomeMinutesChecks` and `RootNavigationChecks` also pass.

A combined run reached the artifact provenance step and stopped on
`App/MemoraDocument.swift:19: cannot find type 'LibraryVisibility'`, although
`LibraryVisibility.swift` is in that check's compile list. The same command
then passed twice in a row when run alone, so this is a long-run
toolchain/compile-order flake, not a source regression. A single completely
green combined run has not been observed and is not claimed.

An earlier run stopped at `ArtifactOperationsChecks` in the company-append
case. The failure reproduced at baseline `cf65070b`. Root cause:
`prepareDocumentArtifact` returned a document without `libraryVisibility`,
while `addDocument` stored a copy with the new visibility, so the reloaded
document did not equal the prepared one. `prepareDocumentArtifact` now records
the same visibility. `ArtifactOperationsChecks` passes with that fix, including
the real company append/reload/edit/regeneration path. The reexport and preview
checks now compare and request with the stored form, and both pass.

The non-artifact tail was run separately and passed:

```sh
bash tools/checks/run-cloud-session-checks.sh
bash tools/checks/run-intelligent-ui-checks.sh
bash tools/checks/run-openui-native-polish-checks.sh
bash tools/checks/run-branch-integration-checks.sh
```

Results: `CloudSessionChecks`, `IntelligentUIStreamingChecks`,
`AgentActivitySummaryChecks`, `JSONRenderChecks`, `OpenUINativePolishChecks`,
`OpenUINativePolishViewTypeCheck`, `ReadabilityGuide` and
`BranchIntegrationChecks` passed. These use mocks for network/model/OS
boundaries; they are not real API, device or visual verification.

## iOS builds

| Configuration | Result |
| --- | --- |
| Debug, iOS Simulator | **Passed** with the final source (`11:52:46` log; `bitrig preview -platform iOS`, launched). |
| Release, iOS Simulator | **Passed** (`12:00:47` log; final code source). |
| Device | Not Run |

## UI

Simulator inspection on iPhone 18 Pro Max (built-in simulator) verified:

- the folder's compact knowledge line appears before knowledge exists and shows
  counts after extraction;
- the explicit “このフォルダの記録から作成” action;
- the knowledge overview with 意思決定 / 未解決 sections;
- a decision detail with status, source title, date and change history;
- the decision-history ledger;
- light and dark appearance for the overview and the ledger.

Screenshots (simulator, sample data only):

![Knowledge overview](intelligence/knowledge-overview.png)

![Knowledge overview in dark mode](intelligence/knowledge-overview-dark.png)

![Knowledge item](intelligence/knowledge-item.png)

![Decision ledger](intelligence/decision-ledger.png)

![Knowledge menu](intelligence/knowledge-menu.png)

The first simulator run exposed three real gaps, now fixed: a summary-only
record produced no candidates because its structured lists were empty
(`SummaryResponseParser` is now reused and cleaned), the job lookup and the
folder rebuild skipped by revision did not include the extraction version, and
there was no way to rebuild knowledge once some items existed (the menu now
offers it).

Still not verified: VoiceOver, Dynamic Type, Reduce Motion, Reduce
Transparency, a narrow device, Japanese IME, a real audio citation playback,
and real (non-sample) records.

## AI quality

Not Run. There is no model extraction path in this branch, so there is no
extraction precision/recall measurement to report. The local extractor is
deterministic and is covered above. Do not describe its fixtures as an LLM
evaluation.

## Performance

Not Measured. No Instruments trace, no 100/1,000/10,000 record dataset, no
SQLite size, no memory peak. The only performance work verified is logical:
Home groups a bounded page, searching scans everything, and the record order is
cached until the collection changes.

## Security and privacy

Host checks cover composition rules and the refusal of unsupported evidence.
Not verified end to end: an actual cloud request, a mid-extraction privacy
change, a workspace switch during extraction, or a restore with a revoked
permission. The extraction path is on-device and makes no network call.

## Real device items still open

- EventKit series identity across a re-sync and two calendars.
- Recording, transcription and summary timing with extraction queued.
- Long recording and battery with the knowledge load and one extraction.
- Backup/restore of a real container, then a relaunch.
- VoiceOver and Japanese IME in the new knowledge screens.
