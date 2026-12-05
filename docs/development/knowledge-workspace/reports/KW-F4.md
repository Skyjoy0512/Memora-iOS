# ページのワークスペース移動（KW-F4）

- Status: PASS（専用E2E）
- Summary: ページ詳細のその他メニューから「ワークスペースに移動」を開き、未分類または個人ワークスペースへ所属を変更する。ページのID・本文・下書き・生成来歴は変えない。
- Changed Files: `App/MemoraModel+Documents.swift`、`App/DocumentDetailView.swift`、`App/DocumentSpacePickerSheet.swift`
- Tests: 統合iOSビルド成功。専用E2E `tests/knowledge-page-workspace-move.e2e.ts` で、ワークスペースAでページを作成し、詳細からBへ移動、Bの成果物に表示されAの成果物から消えることを確認。
- Risks: 未分類への移動、共有・保護・復元中の拒否、移動中の同時編集は未検証。
- Next Action: なし
- Report Path: `docs/development/knowledge-workspace/reports/KW-F4.md`
