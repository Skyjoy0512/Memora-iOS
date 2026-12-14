# Japanese copy review

Date: 2026-12-14
Scope: Japanese UI strings in `App/` (2628 extracted strings), generated-writing
policy, and the 13-case evaluation set.

## UI copy

| Before | After | Why |
|---|---|---|
| このフォルダの知識 | 決定事項と未解決 | Say what the person gets |
| 決定1件・確認候補7件 | 決定1件・確認待ち7件 | 確認候補 is not a state the person knows |
| 記録から知識を作成しています。完了するとここに表示されます。 | 記録を整理中… | The screen can say it is working without a paragraph |
| この候補を却下する | 却下 | The row already says 候補; the verb is enough |
| 内容を修正する | 編集 | Standard iOS edit action |
| 外部AIに共有する記憶 | 共有するデータ | Concrete, not a metaphor |
| 利用可能なAIエージェント | 接続できるエージェント | What the person can do |
| 接続状態を更新 | 更新 | The screen is already about connection |
| 0件オン | オン・0件 | Do not glue a counter to a state |
| BYOKのみ | 未設定 | Remove an internal acronym |
| 以前: … / 理由: … | 以前：… / 理由：… | Japanese full-width colon |
| 選ぶこともできます | 選べます | Remove the hedge |

Privacy, billing, sharing, and irreversible-action explanations were kept, even
when long. Examples: the Bridge share footer, the sample deletion dialog, the
Apple sign-in failure message, and the plan/purchase state.

## Checks

```text
Japanese UI copy audit
  UI strings read: 2628
  blockers: 0
  warnings: 0
  deslop-ja findings on the extracted copy: 10 (advisory)
```

The 10 advisory hits are:
- one repeated 「ます」 ending across a corpus, not one screen;
- 「余白」 in design help text where it is the literal term;
- one internal agent-tool colon, not UI;
- part-of-speech statistics and conditional words such as 接続/構造.

None is a UI defect. The gate treats them as advisory.

## textlint trial

`textlint 15.8.0` + `@textlint-ja/textlint-rule-preset-ai-writing` (main
`ded0e23a`) was installed in a temporary directory, not in the repository.

- A deliberately AI-style Markdown sample produced 5 errors: bold + colon list
  items, bold + em dash, emoji, emoji + bold, and a predicate followed by a
  colon and a list.
- The 13 good outputs from the evaluation fixture produced 0 errors.
- The bad outputs are prose, so the preset does not flag them; vocabulary is
  handled by deslop-ja.

Decision: no Node dependency is added to the app or the default gate. The
preset checks Markdown structure, and the project already runs a
dependency-free vocabulary/structure check. The trial is recorded here.

## Generated writing

`ReadabilityGuide` gained three concise rules, not a second LLM request:

1. Do not fill with empty set phrases (多角的な議論, 今後の方向性,
   関係者間の連携, 総合的に判断, 以上を踏まえ) unless the source used them.
2. Write the decision, reason, owner, deadline, and open question that the
   source supports.
3. Do not keep an empty template section; omit it or keep a short section short.

The rules apply to the cloud summary, on-device summary, Ask AI, the agent, and
resident agents through the existing `ReadabilityGuide` injection points. No
model-specific branch was added.

## Not Run

- A like-for-like generation comparison with a real provider. The evaluation
  fixture exists and is validated statically; a model run needs a configured
  key and the same model before/after.
- Native-speaker review of every screen. The changed screens are listed in the
  audit and can be checked with the screenshots.
