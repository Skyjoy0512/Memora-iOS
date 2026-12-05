# 再開位置

- `feat/knowledge-workspace`。起点 `3ab72c86`。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。
- [監督ランナー手順](../../CODEX_OPENCODE_WORKFLOW.md) に従い、WorkspaceSSDの `Development/Agents/MemoraSupervisor` にある実行結果を照合する。B1、H1、E1、C1、B2、D1、G1、E2は統合済み。
- 監査 `knowledge-audit-moi6yxas`。B1 `run-pa1w4h3w`、C1 `run-519s44ug`、H1 `run-l8ittpwc` は同じ基準で、担当ファイルが重ならない。B2は `run-266eynbq`、E1は `run-72s10oew`、D1は `run-1ir9wac8`、F1初回は `run-s6p2u0x7`（読取エラーで停止）、F1Rは `run-9o11vxpj`。G1は `run-vjutvq1h`、E2は `run-wsb_dz3z`。追加候補はC2 `run-jbkrd4k6`、E3 `run-vk3tr8hp`、D2 `run-s6hnp7cx`、G2 `run-it9fqrsh`。
- 合格候補の差分を独立レビューし、担当範囲・現行ベース・計上したテストを照合して適用する。H1は基準版で意図どおり失敗し、統合版では通過。
- 次はPhase 1の全入口と明示要約を検証し、Bitrigプレビューで詳細と原文を確認する。データ移行や後続UIはゲート通過まで未完了として扱う。
