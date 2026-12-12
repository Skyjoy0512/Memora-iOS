# Intelligence Layer completion — plan

**Product line:** Intelligence, accumulated. 記憶は、知性になる。

This plan covers the work that turns the existing Intelligence Layer into the
product's knowledge foundation: the remaining technical debt, Level 2 semantic
extraction, Ask AI context retrieval, the knowledge surfaces, Person
Intelligence, autonomous agents and the advanced workspace features.

It is executed on `feat/intelligence-completion`, based on
`design/monochrome-identity` (`b62e8dcd`), which already contains the
Intelligence Layer from `feat/intelligence-layer` (`79d389b7`) and the
monochrome brand. Progress is in `INTELLIGENCE_COMPLETION_PROGRESS.md`,
measured results in `INTELLIGENCE_COMPLETION_VALIDATION.md`, choices in
`INTELLIGENCE_COMPLETION_DECISIONS.md`, and the resume point in
`INTELLIGENCE_COMPLETION_HANDOFF.md`.

## Ground rules carried from the existing layer

1. The originals (`Meeting`, `ProjectSource`, `MemoraDocument`, `MemoraTask`,
   `Person`) stay the only source of truth. Knowledge is derived and never
   copied into a second record store.
2. Every derived claim names evidence that resolves to a real original,
   segment, quote, time or page. A model's identifier is never trusted.
3. `KnowledgeStatus` (business state) and `KnowledgeReviewState` (the person's
   view) stay separate. An automatic pass may propose; it may not make current.
4. A confirmed or person-authored value is never silently rewritten.
5. Derived data inherits the strictest privacy of every original; unknown
   privacy denies external use.
6. Home renders without an LLM call; recording, transcription and summary are
   never blocked by extraction.
7. Folder moves and renames do not re-extract. Transcript, summary, document
   body or source replacement does.
8. A deleted original removes only the knowledge it alone supported.
9. A user-selected scope is never widened transitively through a shared source.
10. Nothing here changes the Home / Library / Ask AI structure or the
    monochrome brand.

## Phases and tasks

### Phase 0 — Baseline

| ID | Task |
| --- | --- |
| 0.1 | Branch and recovery tag from the newest commit that has both Intelligence and monochrome |
| 0.2 | Verify the older feature branches are ancestors; port only missing, necessary work |
| 0.3 | Completion plan, progress, validation, decisions, handoff files |

### Phase 1 — Technical debt

| ID | Task |
| --- | --- |
| 1.1 | Persist every job state; job saved before work; success with results in one transaction; recovery; unified lease; retry limit; deleted/old-revision jobs never run; restore does not resume; job history pruning |
| 1.2 | Serialize knowledge writes; optimistic generation check at the store; re-validate source, revision, workspace and permission immediately before commit; a person's confirmed value survives a concurrent extraction |
| 1.3 | Explicit scopes (global, folder, meeting series, selected source, person, workspace); no transitive mixing through a shared source; projectors and retrieval never widen |
| 1.4 | Fail-closed evidence resolution; strictest privacy; invalidation on delete/update; permission and workspace re-check before every external send; team workspace stays refused |
| 1.5 | Move extraction work off MainActor; bound and index the store; cache projections; isolate corrupt rows; a read error is never a silent empty state |
| 1.6 | Series identity: calendar, external identifier, recurrence, folder, participants and time; uncertainty stays a candidate; identifier changes are candidates |

### Phase 2 — Level 2 extraction

| ID | Task |
| --- | --- |
| 2.1 | Two-stage extraction: deterministic local pass (existing) plus a semantic pass that only adds what the local pass cannot infer |
| 2.2 | Provider independence through the existing AI abstraction; structured-output fallback |
| 2.3 | Strict `KnowledgeCandidate` schema; no invented IDs; confidence is a hint, never a decision |
| 2.4 | Extend the validator: quote in original, revision match, time/page bounds, quotation really supports the claim, summary text is not transcript text |
| 2.5 | Semantic change detection: current / proposed / history / reason, without merging distinct facts |
| 2.6 | Extend sources: PDF, web, YouTube, text, Office, notes; no second knowledge DB; general web facts are not project decisions |
| 2.7 | Cost control: only when needed, input/output/retry caps, measured tokens, feature flag |

### Phase 3 — Ask AI integration

| ID | Task |
| --- | --- |
| 3.1 | Context retrieval pipeline combining records, current and past decisions, open questions, people, sources, past exchanges, tasks and changes, selected by question, scope, permission, time and relevance |
| 3.2 | Temporal understanding: current policy, what changed, original plan, why, what is undecided, who said what, contradictions |
| 3.3 | Citation UX: open the existing meeting, transcript position, audio time, PDF page, web page, source or decision history |
| 3.4 | Artifact generation uses the same knowledge context without lowering Office/template quality |

### Phase 4 — Knowledge experience

| ID | Task |
| --- | --- |
| 4.1 | Meeting Diff from actual changes, using existing events, relationships and tasks; no empty sections |
| 4.2 | Meeting Brief from current knowledge, no LLM per open; no duplication |
| 4.3 | Living Document built on `MemoraDocument`, `contentRevision`, `DocumentPageRevision`; generated overview and editable document stay apart; no silent overwrite |
| 4.4 | Decision Ledger / Open Questions: current, candidates, history, resolved, reopened |
| 4.5 | Onboarding Brief with the existing document and share permissions, with a confidentiality check before sharing |
| 4.6 | Moment: jump from a key statement to its recording position without copying audio |

### Phase 5 — Person Intelligence

| ID | Task |
| --- | --- |
| 5.1 | Person context from meetings, projects, statements, requests, decisions, sources and time |
| 5.2 | Attribution only with speaker evidence; uncertainty is held; consent and per-record privacy stay |

### Phase 6 — Autonomous intelligence

| ID | Task |
| --- | --- |
| 6.1 | Folder Agent on `ResidentAgent`, read-only, existing permission rules |
| 6.2 | Proactive recall at the moments the person needs it, bounded and relevant |
| 6.3 | Weekly Intelligence, on demand first, then the existing scheduler within iOS limits |
| 6.4 | Research Watch using existing web research, explicit targets only |

### Phase 7 — Advanced workspace

| ID | Task |
| --- | --- |
| 7.1 | Hybrid search: keep FTS5/BM25, add meaning-based ranking with freshness, evidence and permission |
| 7.2 | Intelligent filing / universal inbox with suggestions, never forced |
| 7.3 | Context Pack shared by Ask AI, artifacts and agents, invalidated on source change |
| 7.4 | Custom vocabulary / smart templates in transcription and summaries |
| 7.5 | Live Context only after recording stability is protected |

### Phase 8 — UI/UX and brand

| ID | Task |
| --- | --- |
| 8.1 | Home / Library / Ask AI structure unchanged; no journal or Projects tab |
| 8.2 | Internal states stay out of ordinary screens |
| 8.3 | Monochrome brand unchanged |
| 8.4 | Native Liquid Glass unchanged; composer and keyboard re-checked |
| 8.5 | Accessibility verified on the simulator, not from design notes |

### Phase 9 — Verification

| ID | Task |
| --- | --- |
| 9.1 | Restore the failing tests; align tests with the spec, not weaken them |
| 9.2 | Concurrency and recovery tests |
| 9.3 | Fixed AI evaluation set; zero fabricated evidence, zero unauthorised sends, zero silent overwrites |
| 9.4 | 100 / 1,000 / 10,000 record performance measurement with a before/after comparison |
| 9.5 | Host checks, quality suite, Debug and Release builds, simulator screens |

### Phase 10 — Report

Final report with commits, architecture, measured results, remaining gaps,
device-only items, rollback and resume instructions.

## Boundaries

- No main merge, no App Store submission, no billing change, no production data
  to an external service.
- Team workspace extraction stays refused until its permission design is
  verified.
- Recording, transcription and summarisation always outrank extraction.
- A stub, a documentation-only change or a screen-only addition is not
  completion. A task is `Verified` only when the named check actually ran.
