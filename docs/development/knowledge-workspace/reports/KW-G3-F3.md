# Pages自動保存とPDFプレビュー

## KW-G3

- Status: PASS（統合）
- Summary: ページ本文のシート編集を、保存操作なしで確定する。確定後は完了、未保存時は保存を出す。復元前、保存先の切替後、書き込み不可の状態では保存しない。SQLiteの同一トランザクションで下書きを消し、同じキーを二重に消さない。
- Changed Files: `App/DocumentEditSheet.swift`、`App/EditorDraftProtection.swift`、`App/MemoraModel+Documents.swift`、`App/InlineMarkdownEditor.swift`、`App/EditableMarkdownDocument.swift`
- Tests: 隔離ビルド、EditorDraftChecks（日本語復元・競合拒否）、ArtifactChecks。iOSで本文を入力して待つだけで保存され、完了から戻って開き直しても本文が残ることを確認。インライン編集中にシート保存しても古い本文へ戻らないことを確認。
- Risks: シート保存とインライン編集が同じ本文を扱うと、後から確定する明示保存を優先する。インライン編集中の未保存文字は、シート保存が新しい場合は破棄される。
- Next Action: なし
- Report Path: `docs/development/knowledge-workspace/reports/KW-G3-F3.md`

## KW-F3

- Status: PASS（ビルド・レビュー。実PDF表示は未検証）
- Summary: LibraryグリッドのローカルPDFは、実ファイルから先頭ページを遅延生成して60×80で表示する。同時2件・待機4件に制限し、スクロールで消えたセルは待機から外れて読み取りを開始しない。保護・復元・シーン・Workspace世代を直前と表示直前に確認し、キャッシュはWorkspace単位で分ける。
- Changed Files: `App/LibraryPDFThumbnail.swift`（新規）、`App/LibraryKnowledgeCard.swift`
- Tests: 隔離・統合のiOSビルド。コードレビューで同時実行・待機上限、キャンセル時の待機解除、保護フラグの直前確認、古い結果の非表示を確認。
- Risks: 実PDFソースがシミュレーターになく、グリッドでの先頭ページ描画は未検証。PDFKit/Quick Lookの実機負荷は未測定。
- Next Action: PDFソースのある端末またはfixtureで表示を確認する。
- Report Path: `docs/development/knowledge-workspace/reports/KW-G3-F3.md`
