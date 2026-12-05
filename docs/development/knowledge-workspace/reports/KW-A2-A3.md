# OpenCode監査報告

OpenCode 2.4.2、`opencode-go/deepseek-v4.1-flash`、基準 `3ab72c86`。読み取り専用の要約。ここで記載するテスト候補は未実行。

## KW-A2 — Workspace・知識

- Status — PASS（調査）
- Summary — `ProjectSource.swift:7,20,73` は単一所属・本文・取得範囲を保持。 `ProjectSearchIndex.swift:34,124` と `SourceContentSearch.swift:12` は索引・本文根拠の共通基盤。 `MemoraModel+ProjectContext.swift:8` は送信スコープを確認。共有は `SharedProject.swift:5` のスナップショット、バックアップは `BackupPackage.swift:31,196` の任意フィールド。
- Changed Files — なし
- Tests — 未実行。Workspace、索引、復元を候補に指定。
- Risks — 索引の重複、元データ削除の波及、個人・共有境界。
- Next Action — 既存IDと互換入口を維持し、所属ごとの絞り込み・解除・索引を段階的に検証。
- Report Path — 本ファイル

## KW-A3 — Library・Pages

- Status — PASS（調査）
- Summary — `LibraryView.swift:372,471` と `LibraryDestinationView.swift:16` が既存表示。 `MemoraDocument.swift:5,60`、`MemoraModel+Documents.swift:21` がページの保存候補。 `InlineMarkdownEditor.swift:73` と `EditableMarkdownDocument.swift:7` は編集の再利用候補。 `NoteAttachmentSelection.swift:6` に順序を保つ既存選択処理。
- Changed Files — なし
- Tests — 未実行。ドキュメント、PDF、メモ添付、コレクションE2Eを候補に指定。
- Risks — Libraryの選択・スワイプとキーボード、編集参照の孤立。
- Next Action — 既存の永続化と共有UIを接続する小さな単位から統合。
- Report Path — 本ファイル
