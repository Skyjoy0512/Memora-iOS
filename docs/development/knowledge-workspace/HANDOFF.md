# 再開位置

- `feat/knowledge-workspace`。基準 `3ab72c86`。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。再開前にローカルHEADとBitrig同期状態を照合する。
- [監督ランナー](../../CODEX_OPENCODE_WORKFLOW.md) の実行はWorkspaceSSDの `Development/Agents/MemoraSupervisor`。B1、C1、B2、D1、D2、G1、G2、E1、E2、E3、B3、H1、H2、H3は統合済み。
- 進行中はF1S `run-oh2vm6x5`（種別判定の修正）、C2R `run-0f0p0xxu`（解除先の明示）、C3 `run-5_ldjp_l`（既存ソース選択）、E4 `run-a12o2b85`。候補の `result.json` のattempts・buildログと実差分を照合する。進行中のrunは終了後に判定する。
- E2Eは外部SSDの `run-7a6w1_pp/e2e` の別端末で実行。3タブとノート作成・再起動再表示が通過。BitrigプレビューでURLの保存先・Archive・ピン留め・日本語ページを操作した。
- 次はF1S/C2Rを再レビューして取り込み、Libraryと参照解除の画面を検証。続けてグリッド・Libraryからのページ作成、原文取得範囲の伝播、Pagesの自動コミット・高度な編集、回帰・実機を進める。
