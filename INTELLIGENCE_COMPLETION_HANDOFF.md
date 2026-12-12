# Intelligence Layer completion — handoff

## Where the work is

- Branch: `feat/intelligence-completion`
- Base: `design/monochrome-identity` at `b62e8dcd`
- Recovery: tag and branch `backup/pre-intelligence-completion` at `b62e8dcd`
- Remote: `origin` (Bitrig git host)

## Resume in five minutes

```sh
cd <project>
git checkout feat/intelligence-completion
git status --short            # must be clean before starting
bash tools/checks/run-knowledge-core-checks.sh
bash tools/checks/run-knowledge-store-checks.sh
bitrig build -destination 'generic/platform=iOS Simulator'
```

Read, in this order:

1. `INTELLIGENCE_COMPLETION_PROGRESS.md` — what is done and what is not.
2. `INTELLIGENCE_COMPLETION_VALIDATION.md` — what actually ran.
3. `INTELLIGENCE_COMPLETION_DECISIONS.md` — why the boundaries are where they are.
4. `INTELLIGENCE_COMPLETION_PLAN.md` — the remaining phases.

## What is safe to continue

Everything below the phase list that is not marked "not started" has landed on
this branch. The last full `run-next-generation-checks.sh` run exited 0.

- Phase 3.4: let Office document/slide creation call the shared context pack
  before writing. The pack already serves Ask AI, briefs, living documents and
  the folder agent; the Office artifact prompt still composes from records.
- Phase 6.3: scheduled weekly intelligence. The weekly document and weekly
  review exist; a background schedule is deliberately not added, because iOS
  chooses the time and an automatic folder document would need a new consent
  decision.
- Phase 7.5: Live Context. Recording stability and recovery are covered, but
  live contextual surfacing is a new surface and should not be added silently.
- Phase 9.2: simulate the app exiting in the middle of a source extraction job
  (terminate, relaunch, verify one job resumes and the audio/source remains).

## Latest commits

- `8a920321` manual research watch
- `c2cc1b29` knowledge-assisted project search
- `1eb5061f` one shared context pack
- `767825fa` weekly review call, artifact check compile fix, write-queue check

## Do not do without a new decision

- Turn `FeatureFlags.isKnowledgeLevel2Enabled` on without a real-model
  evaluation. The mock check proves the rules, not the model.
- Store knowledge in a team workspace. Extraction refuses it by design.
- Reuse a shared item as a write target for a folder. Read-only by design.
- Merge `feat/askai-integrated-scenarios` wholesale.
- Add a tab, journal entry point or Projects screen.
- Change the monochrome palette, wordmark, covers or app icon.

## Requires a device or an account

- Real calendar re-sync and two calendars with the same meeting title.
- A real cloud model run for Level 2 (tokens, precision, latency).
- A real recording with a long transcript while extraction is queued.
- Backup/restore of a real app container followed by relaunch.
- VoiceOver, Dynamic Type, Reduce Motion, Reduce Transparency, Japanese IME.

## Rollback

The whole change is additive except for the model extensions. To roll back a
single area:

- Jobs/serialization: revert `KnowledgeStore`, `KnowledgeExtractionJob`,
  `KnowledgeWriteQueue`, `MemoraModel+Knowledge`, and the two check scripts.
- Level 2: set `FeatureFlags.isKnowledgeLevel2Enabled` to false (already false);
  no stored data depends on it.
- Ask AI: remove the `appendKnowledgeContext` call in `MemoraModel+AI.answer`
  and the `readKnowledge` tool case; the rest of the layer stays.
- Documents: `saveLivingDocument` only adds documents; delete those documents in
  the app if needed. No original was changed.
- Full rollback: `git reset --hard backup/pre-intelligence-completion`.

A backup package written before this work restores normally; a package written
after it carries no jobs and does not resume extraction.
