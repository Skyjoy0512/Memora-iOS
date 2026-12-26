# 2E ライブラリ・タスク・人物 からまとめへ

## 共通への要望

- `QuickAIComposer`（ask 所有）の入力欄の案内文切り替えは、ask 側の追修正で対応済みです（ライブラリ・タスク・単一資料・人物）。
- `PersonFacePickerSheet.swift` は renewal の library で新しく作ったファイルですが `owners.json` に未登録のため、追修正の `check_owner.py --lane library --base 30ec4168` では「受け持ちなし」と表示されます。
- `FolderCreationSheet` / `PersonFacePickerSheet` の「自動に戻す」と「図柄を元に戻す」に、共有 `MemoraFaceBook` の選択解除 API（顔の割り当てを消して名前から自動に戻す）が必要です。現状は写真だけ外しています。
- `TaskEditView`・`PeopleManagerSheet`・`SkillDetailView`・`SummaryTemplateDetailView`・`IntegrationDetailView`（settings / 他受け持ち）は触れていません。タスク編集の3まとまり化、人物管理の行、マーケットプレイス詳細の「こう頼めます」「追加する」ボタンは、共有の `MarketplaceDetailHero` / `Facts` / `Footer` と `TaskRow` を更新したので各持ち主で仕上げてください。
- マイツール（`MarketplaceInstalledStrip`）は項目がない時は見出しごと隠しました。項目がある時だけ表示されます。

## 直しが要るテスト

- `tools/checks/test_folder_overview_presentation.py`: 概要の見出しを `MemoraSectionHeading`（17pt）から見本どおり `sectionHeading`（20pt）にし、最近のファイルはサムネイルなしの文字行に、タスク・決定の「すべて」リンクは見本どおり非表示（VoiceOver のカスタムアクションとして残す）にしました。`ProjectSourceThumbnail` / `serviceAssetName` / `body.weight(.semibold)` の文字列検査は更新が必要です。
- `tools/checks/test_folder_icons_and_source_logos.py`: `FolderOverviewContent` から `ProjectSourceThumbnail` の呼び出しが減ったため、同検査の該当行の更新が必要です。`LibraryFolderRow` の契約文字列は維持しています。
- `tools/checks/test_brand_motion.py`: 全画面 strict のうち、`ToolsView`・`FavoriteFoldersView`・`GlossaryView`・`TaskEditView`・`PeopleManagerSheet` は今回の所有外/未編集のため `.memoraEnter()` が足りていません。所有内の LibraryView / SpaceDetailView / FolderCreationSheet / TasksView / AddTaskView / DocumentsView / AllMeetingsView / PersonDetailView / PeopleView には入れました。
- `tests/marketplace-discovery.e2e.ts`: マーケットプレイスのタブ名を「要約」→「テンプレート」に変えました。スキル詳細の見出し等は所有外のため未変更です。
- `tests/folder-overview.e2e.ts`: 概要の見出し・「すべて」の DOM 形状が変わった場合、ロール/ラベルの期待値を調整してください（アクション名は残しています）。
- `tests/chat-surface.e2e.ts`: `RecordSearchSheet` は `.searchable` をやめ、同じアクセシビリティ名「会議、発言、決定、タスク」と `collection.search.input` を持つ TextField にしました。`getByRole('textbox')` は維持、完了ボタンは「完了」のままです。
- `tests/experience-polish.e2e.ts` / `tests/workflow-polish.e2e.ts`: タスクの見出しが「今日」「これから」（要確認は別枠）に変わり、完了は「全部終わりました」。フィルター解除の識別子は維持しています。

## できなかった所

- `ProjectSourceIntakeSheet` の「カメラで撮る」は、既存の取り込み経路が写真ライブラリ・ファイル・リンク・ノートだけだったため追加していません（「カメラ」の既存機能は他の録音/写真経路にあります）。
- `PersonFacePickerSheet` の「自動に戻す」は共有 `MemoraFaceBook` に解除 API がないため写真だけ外します（要望参照）。選んだ顔の吹き出し口・ななめの反応は簡易版です。
- `FolderSettingsSheet` は新しい1枚のシートとして作り、「その他」メニューの既存項目は残しました。`FolderRulesView` / `AutoFilingSeriesPickerSheet` は既存の個別画面をそのまま残しています。
- マーケットプレイス詳細の「こう頼めます」例文・「追加する」フッター文言は settings 所有の `SkillDetailView` 等にあるため、共有 Hero/Facts/Description/ActionLabel の見た目のみ見本に寄せました。
- `ProjectSourceAddSheet`（ノート編集）は既存の編集・下書き保護を残したまま、取り込みシート `ProjectSourceIntakeSheet` を見本どおりにしました。`LibraryKnowledgeCard` は書き出し DOCX/PPTX がある時だけ `MemoraFileIcon` を使います。

## 実機で見る所

- ライブラリ一覧・フォルダ概要・検索・フォルダ作成・フォルダ設定・人物の顔選択のガラス、触覚、Reduce Motion。
- 顔選択の 0.7 秒の傾きと口パク、図柄選択の 0.36 秒の matchedGeometry、フォルダ固定のピンと並び替え、タスク完了の線とチェック。
- 大きい文字（AX XXXL）での検索ヘッダー、タスク見出し、人物詳細の折り返し、フォルダ設定・取り込みシート・顔選択シートのスクロール。
- カレンダー連携・Gmail 連携・ファイル取り込み・書き出し DOCX/PPTX の実データ動作（シミュレーターでは未検証の経路あり）。
