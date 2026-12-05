# 主要ファイル

基準 `3ab72c86`。行番号は監査時点。

| 領域 | 入口・責務 |
| --- | --- |
| 取り込み | `App/MemoraModel+CaptureCoordinator.swift:85,155,276` 保存後ジョブ、`App/MemoraModel+SourceIntake.swift:10` 重複抑止、`App/MemoraModel+ProjectSources.swift:29` 実処理、`App/MemoraModel+SourceTranscript.swift:4` 提供字幕 |
| 原本・表示 | `App/ProjectSource.swift:7,18,58,73` 所属、取得状態、範囲、抽出文の可用性。 `App/ProjectSourceRow.swift:32` 行状態、`App/ProjectSourceDetailView.swift:26` 詳細、`App/ProjectSourceAddSheet.swift:263` メモ・URL |
| 許可と索引 | `App/RecordAccessPolicy.swift:21` ポリシー、`App/ProjectSearchIndex.swift:34,124` 索引、`App/SourceContentSearch.swift:12` 証拠、`App/ProjectCitation.swift:14` 参照 |
| Workspace | `App/ProjectWorkspaceTab.swift:4` 保存値、`App/SpaceDetailView.swift:20` タブ、`App/MemoraModel+ProjectWorkspace.swift:10` 集計、`App/SharedProject.swift:5` 共有、`App/TeamWorkspace.swift:5` チーム |
| Library | `App/LibraryView.swift:372,471` 表示とソース、`App/LibraryRoute.swift:3` 経路、`App/LibraryDestinationView.swift:16` 遷移 |
| Pages | `App/MemoraDocument.swift:5,60` データと改版、`App/MemoraModel+Documents.swift:21` CRUD、`App/DocumentDetailView.swift:64`、`App/InlineMarkdownEditor.swift:73`、`App/EditableMarkdownDocument.swift:7` |
| 永続化 | `App/MemoraModel.swift:118,759` ソース保存キー、`App/BackupPackage.swift:31,125,196,264` 互換復元、`App/MemoraModel+Backup.swift:399` 一括復元 |

## 今回追加した入口

| 領域 | 入口・責務 |
| --- | --- |
| ソース詳細 | `App/ProjectSourceDetailView.swift` 原文の初期非表示、`App/LibraryPDFThumbnail.swift` グリッドのPDF先頭ページ、`App/LibraryKnowledgeCard.swift` カード |
| Pages | `App/DocumentEditSheet.swift` 自動保存と明示保存、`App/EditorDraftProtection.swift` 下書きの基準照合、`App/InlineMarkdownEditor.swift` インライン編集の外部更新保護、`App/MarkdownURLCard.swift` URL単独段落のカード、`App/PageHistorySheet.swift` 変更履歴と復元 |
| Workspace | `App/SpaceDetailView.swift` 3タブ・検索・チャット管理・履歴取り込み、`App/AIHistoryImportSheet.swift` Ask AI履歴の選択、`App/DocumentSpacePickerSheet.swift` ページの移動先 |
| 検証 | `tests/knowledge-page-url-card.e2e.ts`、`tests/knowledge-workspace-ai-import.e2e.ts` |
