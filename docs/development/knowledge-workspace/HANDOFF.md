# 再開位置

- `feat/knowledge-workspace`。基準 `3ab72c86`。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。再開前にローカルHEADとBitrig同期状態を照合する。
- [監督ランナー](../../CODEX_OPENCODE_WORKFLOW.md) の実行はWorkspaceSSDの `Development/Agents/MemoraSupervisor`。B1、C1、B2、D1、D2、D3、G1、G2、E1、E2、E3、E4、E5、B3、C2R、C3、F1S、F2、H1、H2、H3は統合済み。
- 進行中はG3 `run-ofa4aqii`（Pages自動コミットの同一セッション修正）、D4 `run-cxfsip7a`（Workspace内検索・チャット管理）、F3 `run-jds81jcg`（PDFプレビュー）。候補の `result.json` のattempts・buildログと実差分を照合する。修正時は実行記録の基準コミット・許可ファイル一覧を維持する。
- E2Eは外部SSDの `run-7a6w1_pp/e2e` の別端末で実行。3タブとノート作成・再起動再表示が通過。BitrigプレビューでURLの保存先・Archive・ピン留め・日本語ページを操作した。
- 次はG3/D4/F3を再レビューし、統合ビルドとiOS操作を実施する。自動保存は保存ボタンを使わずに保存され、再起動後にライブラリ・ページ詳細から読めることを確認する。グリッドの複数選択、全文取得範囲、横断回帰と実機は未検証項目を確認する。
- 次の主要機能はPagesの編集コマンド、添付・参照・AI提案と適用、Workspaceへの既存チャット取り込み、ソース別の詳細プレビュー、共有境界と取り込みの全経路検証。
