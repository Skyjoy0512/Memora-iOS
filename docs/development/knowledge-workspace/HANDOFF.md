# 再開位置

- `feat/knowledge-workspace`。基準 `3ab72c86`。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。再開前にローカルHEADとBitrig同期状態を照合する。
- [監督ランナー](../../CODEX_OPENCODE_WORKFLOW.md) の実行はWorkspaceSSDの `Development/Agents/MemoraSupervisor`。B1、C1、B2、D1、D2、D3、G1、G2、E1、E2、E3、E4、E5、B3、C2R、C3、F1S、F2、H1、H2、H3は統合済み。
- 進行中・未統合のOpenCode候補はない。G3（Pages自動コミット）、F3（PDFプレビュー）、D4（Workspace検索・チャット管理）は統合済み。新しい委任では実行記録の基準コミット・許可ファイル一覧を維持する。
- E2Eは外部SSDの `run-7a6w1_pp/e2e` の別端末で実行。3タブとノート作成・再起動再表示が通過。BitrigプレビューでURLの保存先・Archive・ピン留め・日本語ページを操作した。
- 次はD4を再レビューし、統合ビルドとiOS操作を実施する。自動保存は保存ボタンを使わずに保存され、再起動後にライブラリ・ページ詳細から読めることを確認済み。グリッドの複数選択、PDFプレビューの実表示、全文取得範囲、横断回帰と実機は未検証項目を確認する。
- 次はURLカードの実画面確認、Pagesの編集コマンド、添付・参照・AI提案と適用、Workspaceへの既存チャット取り込み、ソース別の詳細プレビュー、共有境界と取り込みの全経路検証。H2はグリッドの複数選択、多数データ性能、実機、実LLM/実ネットワークが未検証。
