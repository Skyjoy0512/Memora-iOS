# Generation quality review

Date: 2026-12-14

## What was audited

- `MeetingSummarizer` / `CloudAIService` / `SummaryPrompt` /
  `SummaryResponseParser`
- `ReadabilityGuide` (cloud rules, compact rules, summary rules)
- Ask AI grounded and agent prompts
- On-device summarizer
- Resident agents
- Knowledge extraction prompt path
- Presentation / document generation prompts

The common policy is `ReadabilityGuide`. There is no second prompt pipeline and
no extra LLM request.

## Change

Three concise rules were added to the existing policy:

- avoid empty set phrases unless the source used them;
- write the decision, reason, owner, deadline, and open question that the
  source actually supports;
- do not keep an empty template section.

The summary parser still requires a closed `<memora-data>` block, valid JSON,
real source segment IDs, and matching quotes. String/object tolerance for
`decisions`, `openQuestions`, and `keyPoints` is unchanged and covered by
`SummaryParserToleranceChecks`.

## Evaluation set

`tools/checks/fixtures/japanese-generation-evaluation.json` has 28 cases
(13 original cases, five added in the 2026-12-15 quality pass, and ten added in
the 2026-12-21 boundary pass):

1. 定例会議
2. 意思決定会議
3. 商談
4. 1on1
5. インタビュー
6. ブレインストーミング
7. 雑談
8. 講義
9. Web記事
10. PDF
11. YouTube文字起こし
12. 短い会議
13. 長時間会議
14. 技術的な議論
15. 決定事項なしの会議
16. 不明瞭な文字起こし
17. 複数資料の横断質問
18. 過去会議との比較
19. 雑談多会議
20. 結論なし会議
21. 60分超会議
22. 複数人会議
23. 方針・担当・金額・期限変更
24. 否定・禁止事項
25. 未確定提案混在
26. 話者分離誤り
27. 専門用語
28. 前回矛盾

Each case records a source excerpt, the expected decision/task/question counts,
must-include facts, must-not-contain hallucinations, a concise good output, and
a slop bad output. The good outputs contain no banned phrase and no invented
owner, deadline, price, or decision.

```text
Generation quality audit
  fixture cases: 28
  required-fact coverage in good baselines: 89/89
  hallucination traps: 61
  failures: 0
```

The audit is static. It proves the policy and trap set exist; it does not prove
model quality. `understanding-gold.json` now has 34 independently annotated
scenarios (including numeric fidelity, open-question recall, negative
constraints, changes of policy/owner/amount/deadline, diarization uncertainty
and previous-meeting contradictions), and `summary_report.py` keeps 0 API
requests while comparing real saved provider runs only after separate approval.

## Model comparison

**Not Run.** No provider key was configured for a controlled before/after run.
The required procedure:

- same provider/model, same prompt version, same input;
- run the 28 Japanese minutes cases before and after the policy change;
- record fact/decision/task/open-question precision and recall, owner/due/numeric
  accuracy, hallucination/critical errors, evidence quotes, empty sections,
  natural Japanese, length, token use, cost, latency, failures and retries;
- do not call a textlint/static score a model-quality improvement.

A future run can use the fixture as the input set and store the raw responses
next to this document.

## Token and cost impact

The cloud `rules` gained one sentence; the compact rules gained one clause; the
summary rules gained one sentence. No additional request is made. The added
text is small relative to the existing guide and affects every generation path
consistently, which is preferable to a per-provider prompt fork.

## Not Run

- Real-model comparison and human rating.
- A test of the on-device model with the new compact clause.
- A regression run on a very long (1h+) recording.
