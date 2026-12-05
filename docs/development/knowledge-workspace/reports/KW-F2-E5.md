# ライブラリ表示とWorkspaceの取得範囲

## KW-F2

- Status: PASS（このタスクの統合）
- Summary: 既存のLibrary設定にグリッドを加え、同じフィルターと保存データを使う。グリッドから複数選択を始めてもカード配置を維持する。Libraryから空白ページを作り、既存のエディターで開く。
- Changed Files: `App/FileListLayout.swift`、`App/LibraryKnowledgeCard.swift`、`App/LibraryView.swift`
- Tests: OpenCodeの2試行目で隔離ビルド成功。統合iOSビルド、実データのカード、ページフィルター、ページ作成・編集、再起動後のグリッド復元を確認。
- Risks: グリッドでの複数選択の実地検証、多数のカード表示、未対応の素材別プレビュー。
- Next Action: F3のPDFプレビューと選択・性能の検証。
- Report Path: WorkspaceSSD `MemoraSupervisor/run-ml8e1v2e`。

## KW-E5

- Status: PASS（このタスクの統合）
- Summary: Workspaceの質問で部分取得・取得範囲未確認の資料を引用する場合、コンテキストの予算内で注記を追加。最後に現行ソースと権限を照合する。
- Changed Files: `App/MemoraModel+ProjectContext.swift`
- Tests: 同一OpenCodeセッションの修正版を隔離ビルド。統合iOSビルド、原文検索の合成テスト、Web復旧のホストテストが成功。
- Risks: 注記を含むプロバイダー要求と実際の回答での反映は未検証。
- Next Action: 要約なしの部分取得資料を使う送信内容と引用の結合テスト。
- Report Path: WorkspaceSSD `MemoraSupervisor/run-rjd70wte`。
