# Ask AI履歴のWorkspace取り込み（KW-C4）

- Status: PASS（専用E2E）
- Summary: Workspaceのその他メニューから「Ask AIの履歴から追加」を開き、保存済みの1交換を質問・回答の2ターンとして新しいチャットへ取り込む。質問の先頭40文字を題名にし、回答のエンジン・モデル・引用を保持する。添付・生成UI・クラウド再送許可・権限はコピーしない。
- Changed Files: `App/MemoraModel+ProjectChat.swift`、`App/SpaceDetailView.swift`、`App/AIHistoryImportSheet.swift`
- Tests: 統合iOSビルド成功。専用E2E `tests/knowledge-workspace-ai-import.e2e.ts` でAI履歴をシードし、メニューから追加したチャットに質問・回答・エンジン表示が残ることを確認。
- Risks: 共有Workspace・保護中・復元中は取り込めない。ホスト検査はmacOSで `#if os(iOS)` によりこのメソッドを除外する。実機・実LLMは未検証。
- Next Action: なし
- Report Path: `docs/development/knowledge-workspace/reports/KW-C4.md`
