# 再開位置

- `feat/knowledge-workspace`。基準 `3ab72c86`。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。再開前にローカルHEADとBitrig同期状態を照合する。
- [監督ランナー](../../CODEX_OPENCODE_WORKFLOW.md) の実行はWorkspaceSSDの `Development/Agents/MemoraSupervisor`。B1、C1、B2、D1、D2、D3、G1、G2、E1、E2、E3、E4、B3、C2R、C3、F1S、H1、H2、H3は統合済み。
- 進行中はF2 `run-ml8e1v2e`（グリッドとページ作成）、G3 `run-ofa4aqii`（Pages自動コミット）、E5 `run-rjd70wte`（Workspace内の取得範囲）。候補の `result.json` のattempts・buildログと実差分を照合する。進行中のrunは終了後に判定する。
- E2Eは外部SSDの `run-7a6w1_pp/e2e` の別端末で実行。3タブとノート作成・再起動再表示が通過。BitrigプレビューでURLの保存先・Archive・ピン留め・日本語ページを操作した。
- 次はC3/D3のiOSプレビューを操作し、F2/G3/E5を再レビューする。グリッド、Pages編集、全文取得範囲、横断回帰と実機は完了判定まで進める。
