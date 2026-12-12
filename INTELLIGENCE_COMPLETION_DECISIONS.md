# Intelligence Layer completion — decisions

Each entry states the choice, why, and what it costs. Measured results are in
`INTELLIGENCE_COMPLETION_VALIDATION.md`; status is in
`INTELLIGENCE_COMPLETION_PROGRESS.md`.

## 1. Baseline is the monochrome branch, not a merge of five branches

`design/monochrome-identity` at `b62e8dcd` already contains the Intelligence
Layer (`79d389b7`) and the monochrome brand. `feat/knowledge-workspace` and
`feat/intelligence-layer` are ancestors. `feat/askai-integrated-scenarios` was
not merged wholesale; its useful rules (person consent, plugin permissions,
artifact sources, web research checks, company Office templates) are already in
the current code or are unaffected. `review/collection-search` does not exist in
this clone or on `origin`.

**Cost:** nothing from the old branch is re-imported. If a missing behaviour is
found later, it is ported as a small change with its own check.

## 2. A job state is a row, and success is one transaction with its result

`pending` and `running` are written before work starts; `failed`, `skipped` and
`cancelled` are written on their own; `succeeded` lands in the same transaction
as the items, evidence, events and relationships it produced. The key stays
`(source, revision, extractionVersion)`, so a second request for the same input
cannot start while a live lease exists.

**Why:** the old code only persisted the success path, so a stop left no
recognisable request and a failure was invisible after relaunch.

**Cost:** a few small writes per extraction. They are bounded and off the
summary path.

## 3. One serial queue on the main actor plus a stored generation

Knowledge writes run through `KnowledgeWriteQueue`; plan, commit and publish are
one turn. The store also checks a generation row inside the SQLite transaction,
so a second process or a restore cannot silently overwrite newer rows.

**Why:** two actors or a lock alone would still allow a stale plan to be
committed after a review.

**Cost:** a refused commit reloads the layer. Conflicts should be rare; when one
happens the write fails visibly rather than winning.

## 4. Scope reads by any supporting original, writes by all of them

An item is readable in a folder when at least one of its citations is in that
folder. It is reconcilable (writable) only when every citation is in scope.

**Why:** a shared source legitimately supports both folders, but an automatic
pass must not change a value that another project depends on. Walking from item
to item through shared sources is never done.

**Cost:** the same subject discussed in two unrelated folders becomes two items.
That is the correct result for two projects; the alternative is a leak.

## 5. A missing citation denies an external purpose

`KnowledgeAccessPolicy` keeps unresolved evidence rows in the list (`map`, not
`compactMap`) and refuses the item when any row is missing or its original has
no permission. On-device reading is unaffected.

**Why:** filtering to the citations that still resolve would silently widen
permission after a deletion.

**Cost:** an item with one deleted citation is not sent externally until it is
reconfirmed.

## 6. Level 2 stays behind a flag, and the model cannot decide identity or state

- `FeatureFlags.isKnowledgeLevel2Enabled` is false.
- The model supplies a subject, not a key; the key is derived locally.
- `resolved` from the model is ignored; resolution needs the reconciler and the
  named question.
- A changed value becomes a proposal only when the model also names the previous
  value, and that value matches exactly one current item of the same kind.
- Confidence is accepted in the schema and never used for a decision.

**Why:** a model that can invent a key or a state can merge two projects or close
a question nobody answered.

**Cost:** lower recall on changes the model cannot quote. That is deliberate.

## 7. Ask AI citations reuse the record numbering

The knowledge block appends to the same `【資料n】` sequence the records already
use, and a knowledge source not already in the block is added with its quote and
audio time. No second citation component is introduced.

**Why:** one numbering keeps the existing link renderer, allowed-target check and
record sheet. A parallel marker system would duplicate that logic.

**Cost:** the knowledge block is bounded and dropped whole if it does not fit,
rather than truncating the records already selected.

## 8. A generated document is always a new document

The living document, handover draft and weekly review are new `MemoraDocument`
rows. There is no in-place regeneration of a document the person edited.

**Why:** a generated overview and an edited document are different artefacts;
overwriting silently would destroy the person's text and its revisions.

**Cost:** repeated generation creates several documents. A later improvement can
offer "update this document" with an explicit merge.

## 9. Person knowledge is participation; speech needs a certain speaker

`memory(of:)` labels knowledge from attended meetings as participation and only
lists a statement when `speakerID` matches or the name is certain and unique.

**Why:** a participant tag is not evidence that the person said or agreed to
anything.

**Cost:** an uncertain speaker's line is not attributed at all.

## 9.1 A rejection is reversible, but never automatic

A rejected candidate is excluded from the ordinary ledger and from later
automatic offers. It stays readable in a separate audit section, and the person
can restore it to `unreviewed`. Restoring records a `restored` event and keeps
the value and evidence.

**Why:** rejecting a bad extraction is a review action, not a destruction of
the record; a mistaken rejection should not need the extraction to be rebuilt.

**Cost:** a restored candidate is offered once more; the person can reject it
again.

## 9.2 A folder-bound agent is scoped per message, not by a global mode

A run sets an `AIPluginExecutionPolicy` carrying the folder and its meeting and
source ids for that message only. The record tools filter by the folder
subtree, the journal is excluded, and knowledge uses the same subtree. A
deleted folder invalidates the request.

**Why:** a global "current folder" would leak into a concurrent chat or a
second resident. The policy already exists for person-scoped chats and is the
right boundary.

**Cost:** the agent sees only the folder, so a cross-folder answer needs the
global Ask AI. That is the intended scope of a folder agent.

## 9.3 Filing is a lexical hint, never an automatic classification

A source suggestion compares the source's title, summary and metadata with the
folder's record titles/summaries and current knowledge. It needs at least three
shared content words and a score of five; generic meeting words are ignored,
and the shared words are shown as the reason. Tapping moves an unfiled source or
adds a second folder reference.

**Why:** an automatic move would be irreversible in the person's mental model
and could file a confidential document into a project they did not choose. A
hint with a reason is cheap to ignore and easy to check.

**Cost:** a source without a summary or with unusual wording gets no
suggestion. That is better than a confident wrong one.

## 9.4 Proactive recall is a suggestion, not a notification

When a proposal or a recent change exists, the empty Ask AI screen shows one
timely suggestion above the usual ones. It stages a draft. No push
notification, badge or extra card is added.

**Why:** a change in a folder is not urgent enough to interrupt, and a stream
of cards would train the person to ignore them. The folder row and the
knowledge overview already carry the counts.

**Cost:** a person who never opens Ask AI sees the change only in the folder.
That is acceptable for the current scope.

## 9.5 Research Watch is explicit and manual

A watch stores a topic and the last public results. A check is one Brave search
on a tap; there is no background schedule, no automatic retry and no record or
attachment in the query. The diff treats the URL as the source identity, so a
renamed title is not a new source.

**Why:** background research would spend the person's API quota without a clear
moment of consent, and iOS background time cannot promise a check time.

**Cost:** a changed page is only noticed when the person taps. That is the
intended boundary until a cost-previewed schedule is designed.

## 9.6 One context pack, one revision

Ask AI, meeting briefs, living documents and the folder agent read the same
`KnowledgeContextPack`. It is built from readable items in one scope, narrows
events and evidence to those items, and carries the layer revision it was built
from. A consumer refuses it when the revision moved.

**Why:** when each consumer selected its own rows, a change in one folder could
appear in another's answer, and a document could be written from rows an answer
never saw. One selection makes the exclusion testable in a single place.

**Cost:** an artifact gets the selection the pack made for its question; a
different grouping means building another pack. That is cheap because the pack
is built from in-memory rows and does not hit the store.

## 9.7 Hybrid search is knowledge-assisted lexical, not an embedding

Project chat keeps FTS5/BM25. When the question names a current subject the
folder's readable knowledge holds, that subject's grams join the same FTS
expression, and the supporting originals get an ordering hint. Freshness, a
page/time location and knowledge support only order chunks with an equal
lexical score. A chunk with a stronger text match always stays first.

**Why:** there is no on-device embedding model in the project, and a cloud
embedding would send every chunk out of the device. Reusing subjects the layer
already derived and permission-checked adds meaning without a new external
dependency.

**Cost:** a subject worded very differently from the document is not found by
this path. It is a hint above the lexical baseline, not a guarantee.

## 10. No navigation change

The diff lives in the record summary, documents go to 資料, and the knowledge
menu stays behind the folder's compact row. Home / Library / Ask AI and the
monochrome brand are unchanged.

**Why:** the product's structure is a deliberate decision and the brand work is
separate. A new tab or a second knowledge screen would regress both.
