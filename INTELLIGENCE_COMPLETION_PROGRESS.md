# Intelligence Layer completion — progress

Updated: 2026-12-12 (session 1, `feat/intelligence-completion`)

States: **Not Started**, **In Progress**, **Implemented** (code exists, build
passes), **Verified** (the named check ran), **Blocked** (needs a device,
account or external service).

Baseline: `design/monochrome-identity` at `b62e8dcd`, which already contains
`79d389b7` (Intelligence Layer) and the monochrome brand. Recovery tag and
branch: `backup/pre-intelligence-completion` at `b62e8dcd`.

## Session 2 — P0 rules and Figma fidelity (2026-12-13)

- Branch `feat/figma-fidelity`, tag `backup/pre-figma-fidelity`.
- `KnowledgeItem` semantic predicates; projection, brief, context and living
  documents no longer present a proposal or disputed value as a decision.
- A stale proposal is withdrawn rather than promoted over a newer value.
- Reaffirmation keeps other meetings' evidence and replaces the re-read
  source's evidence; the fail-closed privacy rule is unchanged.
- UI screens and captures: `UI_IMPLEMENTATION_PROGRESS.md`,
  `UI_VISUAL_VALIDATION.md`, `UI_FIGMA_MAPPING.md`.
- Full suite and builds are recorded in the final validation section.

## Phase 0 — Baseline

| Task | State | Evidence |
| --- | --- | --- |
| 0.1 Branch and recovery tag | Verified | `git` — `feat/intelligence-completion` from `b62e8dcd`, tag and branch `backup/pre-intelligence-completion` |
| 0.2 Older branches are ancestors | Verified | `git merge-base --is-ancestor` for `feat/knowledge-workspace` (`7958aff`), `feat/intelligence-layer` (`79d389b7`). `review/collection-search` is not present locally or on `origin`; no merge attempted. |
| 0.3 Completion documents | Implemented | this file and the four siblings |

## Phase 1 — Technical debt

| Task | State | Evidence |
| --- | --- | --- |
| 1.1 Durable job states, save-before-work, atomic success | Verified | `run-knowledge-store-checks.sh`: all six states survive reload, item+evidence+event+job land together, a refused write leaves nothing |
| 1.1 Unified lease, retry limit, cancel on delete, no old-revision run | Verified | `KnowledgeCoreChecks` job rules; `KnowledgeInvalidation.sourceDeleted` removes job keys; `KnowledgeStore.prune` drops jobs for missing records |
| 1.1 Job history pruning | Verified | `KnowledgeStoreChecks` pruning |
| 1.1 Restore does not resume | Verified | `KnowledgeStoreChecks` restore rows; package carries no jobs (existing backup check) |
| 1.2 Serialized writes + generation conflict | Implemented / Verified at store | `KnowledgeWriteQueue`; `KnowledgeStoreChecks` stale-writer refusal. The actor chain itself is not host-checked. |
| 1.2 Re-validate workspace/source before commit | Implemented | extraction re-checks under the write lock; not exercised with a real concurrent edit |
| 1.2 Confirmed value survives a concurrent extraction | Verified | `KnowledgeCoreChecks.checkSemanticChanges` (protected reaffirmation keeps value, state, review and origin) |
| 1.3 Explicit scopes, no transitive widening | Verified | `KnowledgeCoreChecks.checkScope`; `KnowledgeScopeBuilder` resolves from originals only |
| 1.3 Projection, brief, Ask AI use the scope | Verified | `KnowledgeProjection.make(scope:)`, `meetingBrief` scope, `appendKnowledgeContext` |
| 1.4 Fail-closed evidence resolution | Verified | `KnowledgeCoreChecks.checkAccessPolicy`: one unresolved citation denies an external purpose |
| 1.4 Strictest privacy, workspace and re-check before send | Implemented / partial | `KnowledgeAccessPolicy`, `knowledgeStillReadable`, `contextAvailable` + a final check in `answer`. No real cloud request was made. |
| 1.5 Work off the main actor | Implemented | parse, candidates, digests and normalized text run in `Task.detached`; only plan/commit/publish stay on the main actor |
| 1.5 Bounded store, index, corrupt-row isolation, read failure reported | Verified | `KnowledgeStoreChecks` corrupt row; `KnowledgeScaleChecks` at 10k items; read failure shows a notice |
| 1.6 Series identity stays conservative | Verified (existing) | `MeetingSeriesIdentityChecks`: exact, ambiguous, changed identifier as a candidate, title alone never enough |
| 1.6 Real calendar re-sync | Blocked | needs a device and a real calendar |

## Phase 2 — Level 2 extraction

| Task | State | Evidence |
| --- | --- | --- |
| 2.1 Two-stage extraction | Implemented, flag off | `FeatureFlags.isKnowledgeLevel2Enabled = false`; Level 1 unchanged |
| 2.2 Provider independence | Implemented (cloud) | uses `askAIConfiguration` + `CloudAIService.complete`; on-device model not connected |
| 2.3 Strict candidate schema | Verified | `KnowledgeLevel2Checks`: unknown kind/person/segment dropped, model cannot supply an identity |
| 2.4 Evidence rules | Verified | quote in original, segment bounds, page refused on a meeting, paraphrase refused, summary-only text not treated as a transcript quote |
| 2.5 Semantic change detection | Verified | `KnowledgeCoreChecks.checkSemanticChanges`: named previous value becomes a proposal, ambiguity is not merged, a named question resolves only by exact previous value |
| 2.6 Sources beyond meetings | Verified (local + simulator) | `ProjectSourceKnowledgeExtractor`: PDF/document/note summary facts and notes' own lists, page-bound evidence; web/YouTube/audio/video/image contribute facts, never project decisions; host checks plus a resumed pending job in the simulator; Level 2 for sources Not Started |
| 2.7 Cost control | Implemented | 1 call per extraction, 20 calls per launch, 24k input cap, 4k output cap, 40 claims, 2 retries; usage recorded on the job. Real token counts not measured. |

## Phase 3 — Ask AI

| Task | State | Evidence |
| --- | --- | --- |
| 3.1 Context retrieval from knowledge | Verified (builder) | `KnowledgeContextChecks`; integration built in `answer` and compiled |
| 3.2 Temporal understanding | Implemented | current / proposal / resolved, previous value and reason; question-ranked |
| 3.3 Citation UX | Implemented / partial | knowledge lines reuse `【資料n】`; the number maps to a real record and its excerpt/time. A live answer was not run. |
| 3.4 Artifact generation | Partial / Implemented | the project chat agent, which drafts documents and slides, can call `read_knowledge` for the folder's current decisions, questions and changes with citations. Document templates themselves are unchanged. No live model run. |

## Phase 4 — Knowledge experience

| Task | State | Evidence |
| --- | --- | --- |
| 4.1 Meeting Diff | Verified (builder + simulator) | `KnowledgeDiffChecks`; `MeetingKnowledgeDiffSection` captured light, dark and accessibility-medium. A reaffirmed item is not shown as new. |
| 4.2 Meeting Brief | Implemented | scope-based current knowledge, proposals excluded from current decisions, changes since the last record |
| 4.3 Living Document | Verified (builder) / UI built | `LivingDocumentChecks`; a new document is always created, nothing edited is overwritten |
| 4.4 Decision / Open Questions ledgers | Verified | current / proposals / history; rejected candidates are kept in a separate audit section and can be restored; `KnowledgeCoreChecks` |
| 4.5 Onboarding Brief | Verified (builder) | confidentiality notice and the handover sections |
| 4.6 Moment | Verified (existing) | audio citation check; evidence rows open the recording position |

## Phase 5 — Person Intelligence

| Task | State | Evidence |
| --- | --- | --- |
| 5.1 Person knowledge and statements | Implemented | `PersonMemory.knowledge` / `.statements`, shown in `PersonSupplementarySections`, given to `read_person` |
| 5.2 Attribution rules | Implemented | a statement needs a speaker ID or a certain unique name; participation is labelled as participation, never as speech; person privacy filters still apply |

## Phase 6 — Autonomous

| Task | State | Evidence |
| --- | --- | --- |
| 6.1 Folder Agent | Implemented (build-verified) | `ResidentAgent.folderID` with a required-folder フォルダの番人 preset. A per-message policy limits records, sources, tasks and knowledge to the folder subtree; the journal and other folders are excluded. No live model run. |
| 6.2 Proactive Recall | Partial / Implemented | pre-meeting brief, folder knowledge row, Ask AI knowledge block, source filing suggestions, and a change-aware Ask AI suggestion shown only while a proposal or recent change exists. It stages a draft; no notifications or extra cards. |
| 6.3 Weekly Intelligence | On demand Implemented | `LivingDocumentMode.weekly` from the folder knowledge menu; scheduled run Not Started |
| 6.4 Research Watch | Implemented (manual) | Settings › Web検索 › 調査テーマの監視: explicit topics, one Brave search per tap, URL-based added/removed diff, no schedule or automatic call. Network path not run. |

## Phase 7 — Advanced workspace

| Task | State | Evidence |
| --- | --- | --- |
| 7.1 Hybrid search | Implemented (host check + build) | project chat keeps FTS5/BM25; a subject the question names in the folder's readable knowledge expands retrieval, and freshness, page/time evidence and that support order equal-scoring chunks. Lexical score stays primary; no embedding model. |
| 7.2 Intelligent filing | Implemented (build + host check) | imported sources get up to two folder suggestions from shared content words, with the words shown; tapping moves an unfiled source or adds a reference; no automatic filing. UI not captured. |
| 7.3 Context Pack | Implemented (host check + build) | `KnowledgeContextPack` is built once from the scope and revision, then read by Ask AI, meeting briefs, living documents and the folder agent; any item, event or evidence row outside the scope is excluded, and a stale revision is refused. |
| 7.4 Custom vocabulary | Verified (existing) | glossary + people/project names already reach transcription and summary |
| 7.5 Live Context | Not Started | recording stability outranks it |

## Phase 8 — UI / brand

| Task | State | Evidence |
| --- | --- | --- |
| 8.1 Home / Library / Ask AI structure | Verified (inspection) | no tab or route added; the diff is inside a record, documents go to 資料 |
| 8.2 Internal states out of ordinary screens | Verified (inspection) | jobs and store never rendered; one notice line only on read failure |
| 8.3 Monochrome brand | Untouched | no palette, icon or wordmark changed |
| 8.4 Liquid Glass | Untouched | no new glass surface; the new sections use the existing card |
| 8.5 Accessibility | Partial | light, dark and accessibility-medium captured; largest size is crowded by the fixed composer; VoiceOver and IME not run |

## Phase 9 — Tests

| Task | State | Evidence |
| --- | --- | --- |
| 9.1 Existing tests restored | Verified | full `run-next-generation-checks.sh` completes with exit 0. The former "compile-order flake" was a real missing file in `run-artifact-checks.sh` (compiled `MemoraDocument.swift` without `LibraryVisibility.swift`), not intermittent; it is fixed. PDF partition fixture repaired; backup check includes the Level 2 usage type; source fixtures stub the knowledge hooks |
| 9.2 Concurrency and recovery tests | Partial | store conflict, job states, protected value, scope, revisions stable across processes, pending source job resumed at launch, serialized write queue (no overlap, early return, no lost update, result/failure isolation). App-exit-mid-extraction not simulated. |
| 9.3 AI quality evaluation | Verified (deterministic) | fixed `knowledge-evaluation.json`: precision 1.0, recall 1.0, evidence 1.0, proposals 1/1, duplicates 0, overwrites 0, scope leaks 0, unauthorised sends 0; no real-model run |
| 9.4 Performance | Partial | layer selection measured at 100/1,000/10,000 items (69.67 ms worst at 10k); app launch, scroll and extraction not measured |
| 9.5 Builds and screenshots | Verified | Debug and Release pass; folder and diff captured light/dark/accessibility-medium |

## Known limitations carried forward

- Level 2 is off by default and has not been run against a real model.
- Knowledge extraction still reads meetings only.
- A shared item is readable in every folder that supports it but writable in
  none; a change proposal therefore may need a person's confirmation once per
  folder.
- The in-memory actor queue is not directly host-checked.
- Domain rules preventing a statement from being attributed to a participant
  are implemented, but there is no automated check for `memory(of:)`.
