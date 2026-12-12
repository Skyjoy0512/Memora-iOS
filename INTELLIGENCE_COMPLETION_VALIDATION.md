# Intelligence Layer completion — validation

Environment unless stated otherwise:

- macOS 27.2, Xcode with the iOS 27.2 SDK
- Deployment target iOS 26.0, iPhone app
- Host checks: `swiftc` binaries on this Mac
- Builds: `bitrig build`, iOS Simulator, no device attached
- Date: 2026-12-12

A build or a host check proves only what it names. Nothing here is a claim about
a real model, a real calendar, a real recording session or a device.

## Baseline

| Check | Result |
| --- | --- |
| `git merge-base --is-ancestor feat/intelligence-layer HEAD` | passed (`79d389b7`) |
| `git merge-base --is-ancestor feat/knowledge-workspace HEAD` | passed (`7958aff`) |
| Recovery tag `backup/pre-intelligence-completion` | created at `b62e8dcd` |

## Phase 1 host checks

```sh
bash tools/checks/run-knowledge-core-checks.sh
bash tools/checks/run-knowledge-store-checks.sh
```

**Passed.** `KnowledgeCoreChecks` covers evidence rules, review/state
separation, updates as proposals, resolve/reopen, rejection, projection, ledger
grouping, invalidation, composed permissions, scoped reads and idempotent jobs.
New in this work:

- a shared item is readable in both folders but owned by neither;
- a workspace mismatch is denied;
- an event whose citation is outside the scope is hidden, a user-authored event
  without citations is kept;
- one unresolved citation denies an external purpose while on-device reading
  stays allowed;
- a confirmed value keeps its value, state, review and origin when the same
  value is extracted again, and a reaffirmation event is recorded;
- a named previous value becomes a proposal with its reason; two identical
  previous values are not merged; a named question resolves only on an exact
  previous value;
- a cancelled job never runs again.

`KnowledgeStoreChecks` uses a real temporary SQLite database:

- `pending`, `running`, `failed`, `skipped`, `cancelled`, `succeeded` each
  survive a reload with the same revision and generation;
- an item, its evidence, its event and its success job land in one commit;
- a stale generation is refused and its row is absent;
- a corrupt row is counted and the readable rows still load;
- pruning keeps a running job, removes an expired terminal job and removes a
  job whose meeting no longer exists;
- a restore row set carries no job and does not delete the generation row.

## Phase 2 host checks

```sh
bash tools/checks/run-knowledge-core-checks.sh
```

`KnowledgeLevel2Checks` **passed**:

- a real segment and verbatim quote produce one candidate with the segment id,
  audio times and revision;
- an unknown segment falls back to the record only when the quote is there;
- a paraphrase, an invented quote, a page on a meeting and a two-character
  quote are refused;
- an unknown person and an unknown kind are dropped;
- an action becomes a commitment, not a task;
- the model cannot mark a value resolved or confirm a question;
- a value the local pass already produced is not duplicated;
- 80 claims are bounded to 40;
- malformed JSON and a missing document return nothing; a code fence is read;
- the prompt offers segment ids and participant names and refuses invention.

**Not run:** a real cloud model. There is no token count, latency or
precision/recall measurement for Level 2, and the flag stays off.

### Imported sources

`ProjectSourceKnowledgeChecks` **passed**:

- a PDF summary decision, fact and risk become candidates with the passage's
  page and revision;
- a quote that is not in the passage, a short quote and a fact without a
  reference are refused;
- a web article keeps facts and risks but cannot state a decision or open
  question;
- a note's own explicit decisions and questions are quoted from the note;
- a missing note line is refused, duplicates become one candidate, and no
  passages means no candidates.

`SourceEvidenceValidationChecks` **passed**: the quote must be on the page it
names, a changed fingerprint or revision is refused, a page beyond the document
is refused, a source citation cannot carry an audio time, and a summary-only
source is not treated as an original passage.

`KnowledgeRevisionProcessChecks` **passed**: the meeting and source revisions
are computed in two separate processes and compared byte for byte. It caught a
real bug: `JSONEncoder` key order varies between launches, so a stored job's
revision stopped matching after a restart and the job failed as
`sourceChanged`. The revision now encodes the summary knowledge with sorted
keys.

Runtime pipeline (simulator, fixture): a pending source job was stored for a
two-page PDF-like source. On launch the app resumed it, read the passages,
accepted the decision and the fact whose quotes resolved, refused a third quote
that was not in the passage, and stored the knowledge. The job is `succeeded`
and the folder row reports `意思決定1件・確認候補2件`. The fixture was removed
after the capture.

![Source knowledge](intelligence/completion-source-knowledge.png)

The source storage, import, preparation, web-recovery, audio-import and summary
checks compile the production source paths without the Intelligence Layer; a
shared no-op hook (`ProjectSourceKnowledgeHookStub`) keeps those fixtures
compiling while the real hooks stay in `MemoraModel+Knowledge`. They all pass
again after the source extraction change.

### Decision ledger audit

`KnowledgeCoreChecks` **passed** for the rejected-candidate path: a rejection
sets `reviewState.rejected`, the ordinary ledger still omits it, the rejected
list keeps it with its value and date, and `restoreRejected` returns it to
`unreviewed` with a `restored` event while keeping the value. The item detail
offers the restore only for a rejected item; the ledger footer says automatic
passes will not offer it again by themselves.

**Not captured:** the ledger's rejected section in the simulator (it sits
behind a tap in the knowledge sheet). It is build-verified, not visually
verified.

## Phase 3 host checks

`KnowledgeContextChecks` **passed**:

- a proposal is labelled as a proposal with its previous value and reason;
- a proposal is never shown as the current decision;
- a resolved question is not offered as open;
- a relevant fact is included, an unrelated one is not;
- the question ranks the matching subject first;
- a change is shown both sides and not repeated;
- rendering keeps the caller's citation and invents none;
- a record with no keyword still gets its decisions and open questions.

`KnowledgeDiffChecks` **passed**: new vs repeated, change with reason, a
resolution is scoped to the record that answered it, a resolved question is not
carried, and tasks attach only to their record.

`LivingDocumentChecks` **passed**: current values only, proposals labelled, no
empty sections, the weekly window respected, the handover notice present, and
the source list deduplicated.

## AI evaluation (deterministic)

```sh
bash tools/checks/run-knowledge-evaluation.sh
```

Fixed set: `tools/checks/fixtures/knowledge-evaluation.json` — Japanese weekly
policy change, technical multi-speaker meeting, an ambiguous/paraphrased claim,
and a repeated decision. It is not a model evaluation; Level 2 is off and no
network is used.

| Case | Decisions | Questions | Facts | Proposals | Evidence | Duplicates | Overwrite |
| --- | --- | --- | --- | --- | --- | --- | --- |
| jp-weekly-policy-change | 2/2 | 2/2 | 2/2 | 1/1 | 100% | 0 | 0 |
| technical-multi-speaker | 1/1 | 1/1 | 1/1 | 0/0 | 100% | 0 | 0 |
| ambiguous-and-paraphrase | 0/0 | 0/0 | 0/0 | 0/0 | 100% | 0 | 0 |
| duplicate-and-repeat | 1/1 | 0/0 | 0/0 | 0/0 | 100% | 0 | 0 |

Totals: precision 1.0, recall 1.0, evidence 1.0, proposals 1/1, duplicates 0,
overwrites 0, forbidden 0, scope leaks 0, unauthorised sends 0, model calls 0,
3.6–8.9 ms for the set across runs (host).

The first run exposed a real duplicate: a summary list line and a structured
fact with the same sentence became two items under different keys. The extractor
now orders structured facts first and keeps one item per kind and value, so the
topic identity wins and a later meeting can propose a change.

**Not measured:** Level 2 model precision/recall, token use or latency.

### Project agent knowledge access

`ProjectMentionSelection.readingTools` now includes `read_knowledge`, and the
project chat agent (the path used to draft documents and slides) can call it.
The tool returns the folder's current decisions, open questions, change
proposals and recent changes, each with a `【資料n】` citation registered in the
same list the project chat already renders and opens. Citations are limited to
targets the selection permits and `projectEvidenceAllowed` allows, and the
agent keeps the existing post-run evidence check.

The post-run check now also looks at a record's stored decisions, open
questions and key points, because knowledge evidence may quote one of those
lists rather than the summary or transcript.

Verified by build and `ProjectLongitudinalChecks` (pass), plus the project
mention/design checks. **Not run:** a live cloud model calling the tool, and a
folder-bound resident agent instance.

### Folder-bound resident agent

- `ResidentAgent.folderID` is optional and missing on older agents, which keep
  reading all records.
- The フォルダの番人 preset cannot be saved without a folder. The editor offers
  all folders and explains the scope.
- A run sets an `AIPluginExecutionPolicy` for its own message with the folder,
  the folder's meeting and source ids, and the read tools. The policy is per
  message, so two residents running at once cannot widen each other, and a
  global chat is unaffected.
- `automaticRecordTool` filters records by the folder subtree, excludes the
  journal, and `readKnowledgeTool` uses the same subtree. `read_person` is
  refused by the policy's record limits; reading a source outside the folder is
  refused by the id check.
- A deleted folder invalidates a queued or running request.
- Starting a new chat clears the conversation and its policies; a policy for a
  resident message that is still running is preserved until the run ends, so
  the second half of a run cannot read outside its folder. This was a real gap
  found while wiring the folder policy.

Verified by build and `ResidentLimitsChecks` (pass). **Not run:** a live cloud
model executing the folder agent, and a simulator capture of the editor's
folder picker (it needs Settings navigation).

### Source filing suggestions

`SourceFilingSuggestionChecks` **passed**: the folder sharing content words is
suggested first, an unrelated budget folder is not suggested, a generic meeting
folder produces nothing, a short source produces nothing, the caller's excluded
current folder is not offered, and the limit is honoured. The suggestion is a
lexical hint with the shared words as its reason; no model and no automatic
filing.

The source detail shows up to two suggestions; tapping moves an unfiled source
or adds a second folder reference. It is build-verified. **Not captured:** the
card in the simulator (it needs navigation to a source detail).

### Proactive suggestion in Ask AI

The empty Ask AI screen adds one suggestion while the layer holds a pending
proposal or an update/resolution/reopen in the last two weeks. It appears
before the existing suggestions, stages a draft, and never sends by itself.
Only items the personal workspace can read are counted.

`AgentSuggestionChecks` (in `run-composer-layout-checks.sh`) **passed** for the
suggestion's shape: kind, draft-only behavior, non-empty prompt and title. The
condition itself (`hasRecentKnowledgeChanges`) is model logic verified by build;
it is not a UI capture or a live model run.

### Research Watch

Settings › Web検索 › 調査テーマの監視 stores explicit topics and shows the last
URL-based diff. The person taps 更新を確認 to run one Brave search; the topic is
the only content sent, and nothing runs on a schedule. A failed check leaves the
previous entries intact.

`ResearchWatchChecks` **passed**: URL identity (a title change is not new, a URL
change is), additions and removals, duplicates, empty sides, topic bounds and
Codable round trip. **Not run:** a live Brave call, the settings screen capture,
or any scheduled execution (none exists by design).

### Shared context pack

Ask AI, meeting briefs, living documents and the folder agent now read one
`KnowledgeContextPack` built by `KnowledgeContextPackBuilder`. It narrows items,
events and evidence to the same scope, reports the originals its rendered lines
cite, and carries `knowledgeContentRevision`. Ask AI and the living-document
path refuse a pack whose revision moved before use; the folder agent rebuilds
per request.

`KnowledgeContextPackChecks` **passed**: an item supported by a shared original
is kept while another folder's item, change and evidence are excluded, the
proposal stays available to artifacts, the cited originals are reported, an
empty scope produces nothing, a stale revision is rejected, and the same rows
produce the same lines. Build passed. No live model run; the pack is a selection
change, not a prompt or UI change.

### Knowledge-assisted search

Project chat keeps its FTS5/BM25 retrieval. A question that names a current
knowledge subject adds that subject's grams to the same FTS expression, and
chunks from the originals supporting the subject receive an ordering hint. The
hint is a tie-break: freshness decays over a year, a page/time/photo location
adds a small share, and knowledge support adds the largest share, but a chunk
with a stronger lexical score always comes first. Permission is still resolved
before indexing and again before the context is returned.

`ProjectHybridSearchChecks` **passed**: a long shared word or two shared words
expand while a single short word and a document-only subject do not; superseded
items are excluded; the supporting meeting/source is boosted, a document target
is not; results are bounded and deterministic; equal matches order knowledge >
freshness > location > plain; a stronger lexical match beats a boosted weaker
one; a boosted but unmatched chunk is not pulled in; a disallowed target never
enters; the hint is bounded and non-negative.

`ProjectSearchQualityChecks` **passed unchanged** on its synthetic gold set:
hit@1 23/23, recall@3 1.000, MRR 1.000, precision@3 0.377, unrelated sent
0.161, no-evidence abstain 5/5. The expansion is lexical, drawn from stored
knowledge; it is not an embedding or a semantic model. No live model or UI run.

### Serialized write queue

`KnowledgeWriteQueueChecks` **passed**: twenty-four concurrent turns never
overlap (each `start` is immediately followed by its `end`), an early return
releases the queue for the next turn, one hundred read-modify-write turns across
a suspension lose no update, results come back to their caller, and a failed
turn does not stop the next one. This closes the previous "actor queue is not
directly host-checked" gap; app-exit-mid-extraction is still not simulated.

### Weekly review preparation

The launch path now calls `prepareWeeklyReviewIfNeeded()`, and a calendar-day
change while the app is open rechecks it. The function already existed and is
idempotent per week; it was never invoked. It writes only from stored records
and reuses the document already holding that week, so a review opened earlier
keeps its edits. Build passed; no UI capture.

## Builds

| Configuration | Result |
| --- | --- |
| Debug, iOS Simulator | **Passed** (`bitrig build -destination 'generic/platform=iOS Simulator'`, 14 warnings, all pre-existing deprecations) |
| Release, iOS Simulator | **Passed** after the final change (`bitrig build -configuration Release -destination 'generic/platform=iOS Simulator'`) |
| Device | Not Run |

### Test repairs

- The PDF partition fixture stored a source inside a project but compared the
  stored copy with the pre-store value, which has no `libraryVisibility`. The
  store correctly marks the first stored copy project-only. The check failed
  identically at `b62e8dcd`, so the fixture was corrected (the implementation
  was not weakened). `run-pdf-partition-checks.sh` passes afterwards.
- The backup check compiles `KnowledgeExtractionJob`; it now also compiles
  `KnowledgeLevel2Usage`, which the job refers to.
- Source storage/import/summary fixtures compile the production source paths
  without the knowledge layer; a shared no-op hook keeps them compiling.

## Full quality suite

```sh
bash tools/checks/run-next-generation-checks.sh
```

The combined run now completes with **exit 0** (the last run in this session
printed `EXIT:0`). The previously reported compile-order flake was not
intermittent: `run-artifact-checks.sh` compiled `App/MemoraDocument.swift`
without `App/LibraryVisibility.swift`, so that step failed deterministically
while the separate provenance script passed. Adding the missing file fixed the
suite; no check was weakened and no assertion was skipped.

Earlier in this work the suite found two real fixture breaks
introduced by the new code: `AgentTool`'s schema had taken a dependency on
`KnowledgeKind`, and `PersonMemory` on the knowledge enums. Both were removed
and the fixtures no longer need the knowledge layer.

**Not covered:** a real recording, a real transcription, a real model, a real
calendar, a device.

## UI

Captured on the built-in iPhone 18 Pro Max simulator with the current build.

Fixture: two records of one calendar series (12/5 and 12/11) in the folder
商品企画（確認用）, each with a summary and a transcript. The local extractor ran
on both and the resulting items, evidence and events were stored in the app's
SQLite database. This is fixture data, not a real recording and not a model
run. The repeated decisions (リリース日, 予算) are reaffirmed in the second
record; only 会場 is new, 認証方式 is newly open, and 公開範囲 stays carried.
The diff shows exactly those three.

![Folder knowledge](intelligence/completion-folder.png)

The folder row reports `意思決定3件・未解決2件・確認候補5件` from the stored
items, and the two records are listed under it.

![Meeting diff](intelligence/completion-meeting-diff.png)

`前回からの変化` appears above the summary. A repeated decision is not shown as
new.

![Meeting diff in dark mode](intelligence/completion-meeting-diff-dark.png)

![Meeting diff at accessibility-medium](intelligence/completion-meeting-diff-large-text.png)

At the largest accessibility size the fixed composer occupies most of the
first screen; the card itself lays out correctly at accessibility-medium, and
at the largest size it is reachable by scrolling but the initial view is
crowded. This is the existing footer behaviour, not a new layout.

**Not captured:** the knowledge overview sheet and the document menu (both
need a tap beyond the built-in simulator's scriptable surface in this
session), the person knowledge sections, the pre-meeting brief with changes,
and an answer carrying a `【資料n】` knowledge citation (no cloud model is
connected).

**Not verified:** VoiceOver, Reduce Motion, Reduce Transparency, Japanese IME,
a narrow iPhone, and the largest Dynamic Type size beyond the note above.

## Performance

### Layer scale (host, measured)

`tools/checks/KnowledgeScaleChecks.swift`, optimised build, on this Mac. It
generates 100 / 1,000 / 10,000 derived items with evidence and events and times
the three selection paths added in this work. It is not an app-launch, Library
scroll or recording measurement.

| Items | Context selection | Folder projection | Meeting diff |
| --- | --- | --- | --- |
| 100 | 0.72 ms | 0.07 ms | 0.62 ms |
| 1,000 | 6.70 ms | 0.58 ms | 1.07 ms |
| 10,000 | 69.67 ms | 6.03 ms | 38.70 ms |

The check fails if any path reaches one second at 10,000 items. Grouping the
event history by item before the selection loop removed a per-item scan of the
whole event list; the remaining cost is the question-term scan over every
current item.

**Not measured:** app launch, Home, Library, scrolling, SQLite size, memory,
CPU, extraction time and the effect on recording/transcription. No before/after
comparison of the whole app is claimed.

Logical changes not counted above:

- parsing, candidate building, revision hashing and text normalisation run off
  the main actor;
- the record text is normalised once per extraction instead of once per
  candidate;
- folder reads use an index from source id to item ids instead of scanning the
  layer for every folder;
- the store bounds each row kind and reports truncation.

Do not describe these as a measured speed-up of the app.

## Security and privacy

Host checks cover composition, fail-closed resolution, workspace separation and
scope widening. **Not verified end to end:** an actual cloud request, a privacy
change during an extraction or during a request, a workspace switch during
extraction, a restore with a revoked permission.

## AI quality

Only deterministic and mock evaluation exists. Level 2 has not been run against
a model, so there is no precision/recall measurement. The required zero counts
(fabricated evidence, unauthorised sends, silent overwrite) are enforced by
tests and construction, not by a model evaluation:

- fabricated evidence: the parser and validator drop every claim without a
  resolvable quote (host check);
- unauthorised send: fail-closed resolution and a pre-request re-check
  (host check for the policy, code path by inspection);
- silent overwrite: a confirmed item is not rewritten (host check).

## Real device items still open

- EventKit series identity across a re-sync and two calendars.
- A real cloud model run for Level 2, with token and latency figures.
- A long recording with extraction queued, measured for CPU, thermal and
  battery.
- Backup/restore of a real container, then a relaunch.
- VoiceOver, Japanese IME and large Dynamic Type in the new sections.
