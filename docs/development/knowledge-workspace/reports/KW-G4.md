# ページの変更履歴（KW-G4）

- Status: PASS（専用E2E）
- Summary: ページの編集セッションを閉じたとき、そのセッション開始時の題名・本文を履歴へ残す。自動保存ごとには増やさない。詳細のその他から変更履歴を開き、版を読んで「この版に戻す」で復元できる。復元前の内容も履歴へ残し、読書用・編集用の下書きを破棄する。履歴は20件まで。
- Changed Files: `App/DocumentPageRevision.swift`（新規）、`App/MemoraDocument.swift`、`App/MemoraModel+Documents.swift`、`App/DocumentEditSheet.swift`、`App/PageHistorySheet.swift`（新規）、`App/DocumentDetailView.swift`
- Tests: 統合iOSビルド成功。専用E2E `tests/knowledge-page-history.e2e.ts` で、最初の版→二番目の版→履歴から最初の版へ復元し、詳細にその本文が戻ることを確認。
- Risks: 20件上限、共有・保護時の拒否、復元中の同時編集、バックアップ復元後の履歴は未検証。
- Next Action: なし
- Report Path: `docs/development/knowledge-workspace/reports/KW-G4.md`
