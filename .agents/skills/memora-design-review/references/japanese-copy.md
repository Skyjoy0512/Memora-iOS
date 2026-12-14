# Japanese UI copy

Write what the person gets, not how the system is built. Short, concrete, and
consistent with the words already on the screen.

## Prefer

| Instead of | Write |
|---|---|
| このフォルダの知識 | 決定事項と未解決事項 |
| 外部AIに共有する記憶 | 共有するデータ |
| 利用可能なAIエージェント | 接続できるエージェント |
| 記録から知識を作成しています。完了するとここに表示されます。 | 記録を整理中… |
| この候補を却下する | 却下 |
| 内容を修正する | 編集 |
| 接続状態を更新 | 更新 |
| 外部AIへの共有を有効にする | 共有を有効にする |

The table is a direction, not a find-and-replace list. Keep the context.

## Rules

- A heading names the content; it does not explain the feature.
- One sentence is enough for a footer when the fact is simple. Keep the longer
  text for privacy, billing, data sharing, irreversible actions, and auth.
- Buttons are verbs: 保存, 追加, 共有, 接続, 解除, 削除. Avoid 〜することを許可,
  〜を実行します, 〜を押下.
- Do not repeat the heading in the first sentence of the body.
- Do not use 多角的, 包括的, シームレス, 本質的, 不可欠, 円滑, 最適化を進める,
  関係者間の連携, 総合的に判断, 今後の展望, 以上を踏まえ, 浮き彫り, 〜と言えるでしょう
  in UI copy. A generated transcript may contain them; the interface must not.
- Do not use 開発者向けの内部名 (fingerprint, payload, schema, token) in the
  first-run path. Put the exact term in the detail screen or the help text.
- Do not use マーケティング調 (圧倒的, 革新的, 次世代, たった一つ) unless it is a
  real, sourced claim.
- Keep accessibility labels independent of the visible text when the visible
  text is short. A label may be longer and more explicit.
- Japanese punctuation: 。 for a sentence, 、 for a clause, no space before a
  full stop. Use 「」 for a quoted label; use 『』 only for a work.
- Use the real ellipsis `…`.

## Generated minutes and answers

- Lead with what was decided or what the person can do. Then the reason,
  condition, owner, and date that the source supports.
- Do not invent an owner, a deadline, a reason, or a causal link.
- Do not turn a proposal, a question, or a rejected idea into a decision.
- Do not fill every template section. An empty section is omitted; a section
  with one short fact stays short.
- Do not repeat the overview in the detail. Do not restate the same fact under
  two headings.
- Quote or cite the record for a claim that is not obvious. Keep the source
  segment, speaker, time, and page.
- Do not write "AIが分析しました", "多角的に検討しました", or a process log in the
  answer.

## Errors

Say what failed, what is unchanged, and what the person can do next. Never use
"エラーが発生しました" alone, "Oops", or a fake retry that cannot work.
