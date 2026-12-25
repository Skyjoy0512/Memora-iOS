# デザイン統一 画面・シート一覧

最終更新: 2026-12-25。`Memora_list_consistency_prompt.md` の 2-1〜2-11 に対する、利用者が開ける画面とシートの一覧。
`navigationTitle`、`.sheet`、`.fullScreenCover` をソースから抽出し、DEBUG / 検証用の Example・Lab・Gallery は対象外とした。
「ずれ」は未確認の画面では空欄、確認・修正した画面だけ記録する。画像確認も未実施は空欄。
Step 1〜3（共通部品・毎日見る画面）まで記録済み。Step 4〜8 は未着手で、長い一覧の全画面はこれから記録する。

## 毎日見る画面（Step 1〜3 対象）

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか |
|---|---|---|---|---|
| ホーム | ルートタブ（NavigationStack） | 2-1, 2-2, 2-5, 2-7（題名位置・補足色・区切り線・記録行） | d8fb8d9d, 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| ライブラリ | ルートタブ（NavigationStack） | 2-1, 2-2, 2-3, 2-5, 2-7（補足色・独自寸法・一覧行） | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| 未分類 / すべてのファイル | NavigationStack push | 2-1, 2-2, 2-7（記録行・見出し） | 6f4363df |  |
| フォルダ（概要・ファイル・チャット・成果物） | NavigationStack push | 2-1, 2-2, 2-3, 2-5, 2-6, 2-7（タブ・行・独自寸法） | 6f4363df | 440pt Light/Dark・393/375pt（概要・ファイル）確認済み |
| フォルダ見出し | フォルダ画面内ヘッダー | 2-1, 2-2, 2-3 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| フォルダ概要 | フォルダ画面内 | 2-1, 2-2, 2-7（見出し・行・矢印） | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| 記録 | NavigationStack push | 2-1, 2-2, 2-5, 2-6 | 6f4363df | 440pt Light/Dark 確認済み（要約・文字起こし・ノート） |
| Ask AI / 検索 | ルートタブ / シート | 2-1, 2-2, 2-3, 2-5, 2-7 | 6f4363df | 440pt Light/Dark（空・ヘッダー・検索結果）・393/375pt（空）確認済み |
| Ask AI ヘッダー | Ask AI 画面上部 | 2-1, 2-2, 2-3, 2-5 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| モデル選択 | NavigationStack push | 2-1, 2-2, 2-3, 2-7 | 6f4363df |  |
| 提供元選択 | NavigationStack push | 2-1, 2-2, 2-7 | 6f4363df |  |
| モデルを選択 | シート | 2-1, 2-2, 2-8 | 6f4363df | 393/375pt 確認済み（440pt は E2E で表示確認） |
| 設定 | シート（NavigationStack） | 2-1, 2-2, 2-3, 2-5, 2-7, 2-8 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| 設定カテゴリ | 設定内 NavigationStack push | 2-1, 2-2, 2-7 | 6f4363df | 375pt 確認済み（表示と触覚） |
| サイドバー | ルート全画面ドロワー | 2-1, 2-2, 2-3, 2-7 | 6f4363df | 440pt Light/Dark 確認済み |
| 設定フッター | サイドバー下部 | 2-1, 2-2, 2-3 | 6f4363df | 440pt Light/Dark 確認済み |
| ＋メニュー | シート | 2-1, 2-2, 2-3, 2-8 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み |
| 録音画面 | シート | 2-1, 2-2, 2-3, 2-8 | 6f4363df | 440pt 確認済み（recording-lifecycle の expanded 表示） |


## Step 1〜3 の共通部品・例外・検査

- 共通部品: `MemoraMenuLink` / `MemoraMenuValueLink` / `MemoraMenuRowContent`（メニュー行と12pt矢印、ネイティブ矢印は非表示）、`MemoraDisclosureArrow`、`MemoraRowDivider`、`MemoraRowSeparatorGuides`（Listの区切り線を文字左端〜右余白へ）、`MemoraSectionPicker`（`MemoraTextTabBar`を統合）、`MemoraNavigationStyle`（ルート画面の左寄せ題名）、`ToolbarMenuActionItem` / `ToolbarMenuGlyph`（独立した丸のツールバーメニュー）、`MemoraSheetConfiguration`（背景・つまみ・OS角丸）、`MemoraEmptyState`、`MemoraSpacing.rowMinHeight / rowDetailedHeight`、`MemoraIconMetrics.emptyState`、`MemoraFormat.dateTime`
- 承認済み・例外: Homeのカレンダー日付タイル（英語月・赤・42pt・8/18pt固定文字）、回答操作の20ptアイコン用フォント、パレット実装のスクリムとIncrease Contrast色、共有画像・要約ポスター・スライド・AI図解の書き出し絵柄、写真上の削除記号と暗幕、人物写真背景。理由は `tools/checks/test_design_consistency.py` の `EXCEPTIONS` に記録。
- 再発防止: `tools/checks/test_design_consistency.py` が `tools/checks/design_consistency_baseline.json` のファイル別上限を検査し、`.foregroundStyle(.secondary)` などの色、`.system(size:)` / `memoraFont(`、数値の余白・角丸、`.bordered`、`.insetGrouped`、`ContentUnavailableView`、シート角丸、共通部品外の `chevronRight`、2-11の禁止語を増やさない。Step 1〜3の毎日画面は承認済み例外とStep 7で変更する文言を除き、この検査の違反0。
- 検証（Step 3時点）: `run-design-refresh-checks.sh` 合格（`test_design_consistency.py` 7件を含む）、`run-native-polish-checks.sh` は blocker 0、Debug/Release の iOS Simulator ビルド成功。440pt の視覚キャプチャ52枚（Light/Dark）、393/375pt の主要画面、393/440pt の AX XXXL、対象E2E 38件が合格。フルE2Eの再実行と156枚の視覚回帰基準画像の比較・更新は未実施（既存基準は変更前のまま）。VoiceOver の音声読み上げと実機確認は未実施。
- 未実行・後続: Step 4〜8（一覧と検索、設定詳細と全シート、独自UI画面、文言、旧部品削除）、`DESIGN.md` 2章の反映、全E2E、視覚回帰の基準画像更新は未実施。実機確認は `Device Pending`。

## 全画面（ナビゲーション画面）

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか |
|---|---|---|---|---|
| 1枚サマリー（MeetingSummaryPosterSheet.swift） | NavigationStack 画面 |  |  |  |
| 65レイアウトの表示検証（PresentationCatalogView.swift） | NavigationStack 画面 |  |  |  |
| AIで1枚に整理（MeetingInfographicGenerationSheet.swift） | NavigationStack 画面 |  |  |  |
| AIで一部を修正（PresentationRevisionView.swift） | NavigationStack 画面 |  |  |  |
| AIクレジット（AICreditsView.swift） | NavigationStack 画面 |  |  |  |
| APIキー（APIKeySheet.swift） | NavigationStack 画面 |  |  |  |
| Ask AIの下書き（ComposerDraftRecoveryView.swift） | NavigationStack 画面 |  |  |  |
| Ask AIの履歴から追加（AIHistoryImportSheet.swift） | NavigationStack 画面 |  |  |  |
| Gmail（GmailSettingsView.swift） | NavigationStack 画面 |  |  |  |
| MCP（MCPServersView.swift） | NavigationStack 画面 |  |  |  |
| Memora Bridge（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  |
| Memoraに聞く（AIQuestionView.swift） | NavigationStack 画面 |  |  |  |
| Memoraへの接続（MCPSettingsView.swift） | NavigationStack 画面 |  |  |  |
| Notion（NotionSettingsView.swift） | NavigationStack 画面 |  |  |  |
| PDFを分けて追加（PDFSourcePartitionSheet.swift） | NavigationStack 画面 |  |  |  |
| QRコード（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  |
| Text(title)（RecorderAudioImportView.swift） | NavigationStack 画面 |  |  |  |
| Webhook（WebhookSettingsView.swift） | NavigationStack 画面 |  |  |  |
| Web検索（WebResearchSettingsView.swift） | NavigationStack 画面 |  |  |  |
| \(document.kind.label)を編集（DocumentEditSheet.swift） | NavigationStack 画面 |  |  |  |
| \(folderIDs.count)件を移動（FolderBulkMoveSheet.swift） | NavigationStack 画面 |  |  |  |
| \(provider.label)のモデル（LLMModelPickerView.swift） | NavigationStack 画面 |  |  |  |
| current?.name ?? "会社テンプレート"（CompanyTemplateDetailView.swift） | NavigationStack 画面 |  |  |  |
| detailTitle（KnowledgeItemDetailView.swift） | NavigationStack 画面 |  |  |  |
| file.name（AttachmentCitationList.swift, ConversationAttachmentView.swift） | NavigationStack 画面 |  |  |  |
| hasOtherProjectSelection ? "フォルダを変更" : "フォルダに移動"（BulkSpacePickerSheet.swift） | NavigationStack 画面 |  |  |  |
| isFolderSelectionMode ? "\(selectedFolderIDs.count)件を選択" : "ライブラリ"（LibraryView.swift） | NavigationStack 画面 |  |  |  |
| isNew ? "エージェントを追加" : "エージェントを編集"（ResidentAgentEditor.swift） | NavigationStack 画面 |  |  |  |
| isNew ? "スキルを作成" : "スキルを編集"（SkillEditorView.swift） | NavigationStack 画面 |  |  |  |
| isNew ? "送り先を追加" : "送り先を編集"（WebhookEditor.swift） | NavigationStack 画面 |  |  |  |
| isSelectionMode ? "\(selectedTargets.count)件を選択" : space.name（SpaceDetailView.swift） | NavigationStack 画面 |  |  |  |
| kind == .decision ? "意思決定の履歴" : "未解決事項の履歴"（KnowledgeLedgerView.swift） | NavigationStack 画面 |  |  |  |
| layout.name（CompanyPresentationLayoutView.swift） | NavigationStack 画面 |  |  |  |
| mode.title（FolderPickerSheet.swift） | NavigationStack 画面 |  |  |  |
| model.customTemplates.contains { $0.id == template.id } ? "テンプレートを編集" : "テンプレートを作成"（SummaryTemplateEditor.swift） | NavigationStack 画面 |  |  |  |
| notice.name（OpenSourceLicensesView.swift） | NavigationStack 画面 |  |  |  |
| original == nil ? "抽出情報を追加" : "抽出情報を編集"（SummaryFactEditor.swift） | NavigationStack 画面 |  |  |  |
| photo.recordTitle（ProjectPhotoViewer.swift） | NavigationStack 画面 |  |  |  |
| plugin.name（AIPluginSetupView.swift, ComposerMentionStrip.swift） | NavigationStack 画面 |  |  |  |
| post.definition.kind == .skill ? "スキル" : "テンプレート"（CommunityPostDetailView.swift） | NavigationStack 画面 |  |  |  |
| preset.name（MCPServiceSettingsView.swift） | NavigationStack 画面 |  |  |  |
| report.mode.label（WebResearchDetailView.swift） | NavigationStack 画面 |  |  |  |
| revision.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "変更履歴" : revision.title（PageHistorySheet.swift） | NavigationStack 画面 |  |  |  |
| scope.title（LibraryCollectionView.swift） | NavigationStack 画面 |  |  |  |
| screenTitle（OmiPairingView.swift） | NavigationStack 画面 |  |  |  |
| section.title（MarketplaceCatalogView.swift） | NavigationStack 画面 |  |  |  |
| section?.title ?? "マーケットプレイス"（ToolsView.swift） | NavigationStack 画面 |  |  |  |
| server.validatedPreset?.name ?? (isNew ? "接続先を追加" : "接続先を編集")（MCPServerEditor.swift） | NavigationStack 画面 |  |  |  |
| source.kind == .note ? "資料" : "ソース"（ProjectSourceDetailView.swift） | NavigationStack 画面 |  |  |  |
| source.title（ProjectPDFView.swift, SourceMediaPlayerView.swift） | NavigationStack 画面 |  |  |  |
| tab == .contacts ? "連絡先" : ""（DialerView.swift） | NavigationStack 画面 |  |  |  |
| thread.title（ProjectChatView.swift） | NavigationStack 画面 |  |  |  |
| title（FolderSelectionSheet.swift, LocalSourceMediaPlayerView.swift, MemoraSettingsPage.swift） | NavigationStack 画面 |  |  |  |
| 「\(folder.name)」を移動（MoveFolderSheet.swift） | NavigationStack 画面 |  |  |  |
| お気に入り（FavoriteFoldersView.swift） | NavigationStack 画面 |  |  |  |
| すべての会話（AllMeetingsView.swift） | NavigationStack 画面 |  |  |  |
| ウィジェットとショートカット（IOSIntegrationSettingsView.swift） | NavigationStack 画面 |  |  |  |
| オンライン会議（OnlineMeetingCaptureView.swift） | NavigationStack 画面 |  |  |  |
| オープンソースライセンス（OpenSourceLicensesView.swift） | NavigationStack 画面 |  |  |  |
| コネクタ（ConnectorHubView.swift, IntegrationDetailView.swift） | NavigationStack 画面 |  |  |  |
| コミュニティ（CommunityCatalogView.swift） | NavigationStack 画面 |  |  |  |
| コミュニティに投稿（CommunityPublishSheet.swift） | NavigationStack 画面 |  |  |  |
| コミュニティアカウント（CommunityAccountView.swift） | NavigationStack 画面 |  |  |  |
| ジャーナル（保管）（JournalArchiveView.swift） | NavigationStack 画面 |  |  |  |
| スキル（SkillDetailView.swift, SkillsView.swift） | NavigationStack 画面 |  |  |  |
| スライドを編集（PresentationEditorView.swift, PresentationSlideEditor.swift） | NavigationStack 画面 |  |  |  |
| ソースを追加（ProjectSourceIntakeSheet.swift） | NavigationStack 画面 |  |  |  |
| タスク（TasksView.swift） | NavigationStack 画面 |  |  |  |
| タスクを編集（TaskEditView.swift） | NavigationStack 画面 |  |  |  |
| タスク候補を編集（AgentTaskDraftEditor.swift） | NavigationStack 画面 |  |  |  |
| チャット（ProjectChatsView.swift） | NavigationStack 画面 |  |  |  |
| チャットに追加（AIChatAttachmentSheet.swift） | NavigationStack 画面 |  |  |  |
| チームで共有されたもの（TeamSharesView.swift） | NavigationStack 画面 |  |  |  |
| チームに参加（TeamJoinSheet.swift） | NavigationStack 画面 |  |  |  |
| チームを作成（TeamCreateSheet.swift） | NavigationStack 画面 |  |  |  |
| テキストを選択（AIAnswerTextSelectionView.swift） | NavigationStack 画面 |  |  |  |
| テンプレート（SummaryTemplateDetailView.swift） | NavigationStack 画面 |  |  |  |
| デバイス詳細（OmiDeviceDetailView.swift） | NavigationStack 画面 |  |  |  |
| データの保存先と外部送信（PrivacyStorageView.swift） | NavigationStack 画面 |  |  |  |
| バックアップ（SettingsBackupView.swift） | NavigationStack 画面 |  |  |  |
| フォルダ（DocumentSpacePickerSheet.swift） | NavigationStack 画面 |  |  |  |
| フォルダの図柄（FolderIconPickerSheet.swift） | NavigationStack 画面 |  |  |  |
| フォルダを作成（FileCreationSheet.swift） | NavigationStack 画面 |  |  |  |
| プライバシー（ProjectSourcePrivacySheet.swift） | NavigationStack 画面 |  |  |  |
| プライバシーと外部送信（RecordPrivacySettingsView.swift） | NavigationStack 画面 |  |  |  |
| プラン（PaywallView.swift） | NavigationStack 画面 |  |  |  |
| プロジェクトにまとめる（WebResearchSaveSheet.swift） | NavigationStack 画面 |  |  |  |
| プロバイダー（LLMProviderPickerView.swift） | NavigationStack 画面 |  |  |  |
| プロフィール（ProfileEditorView.swift） | NavigationStack 画面 |  |  |  |
| ヘルプ（SettingsNotesView.swift） | NavigationStack 画面 |  |  |  |
| ホーム（HomeView.swift） | NavigationStack 画面 |  |  |  |
| マイツール（MarketplaceInstalledView.swift） | NavigationStack 画面 |  |  |  |
| メモを編集（ProjectNoteEditSheet.swift） | NavigationStack 画面 |  |  |  |
| メモリ（AIMemoryView.swift） | NavigationStack 画面 |  |  |  |
| メールから追加（GlossaryMailSuggestionsView.swift） | NavigationStack 画面 |  |  |  |
| メール下書き（MailDraftSheet.swift, MailDraftsView.swift） | NavigationStack 画面 |  |  |  |
| モデルの上限（ModelCapabilitiesView.swift） | NavigationStack 画面 |  |  |  |
| モデルを登録（RegisteredLLMEditor.swift） | NavigationStack 画面 |  |  |  |
| モデルを選択（AIChatModelSheet.swift） | NavigationStack 画面 |  |  |  |
| ライフログを追加（LifeLogCreationSheet.swift） | NavigationStack 画面 |  |  |  |
| ライブラリから追加（ProjectFilePickerSheet.swift, WorkspaceLibrarySourcePicker.swift） | NavigationStack 画面 |  |  |  |
| ローカル音声会話（LocalVoiceModelSetupView.swift） | NavigationStack 画面 |  |  |  |
| ワークスペースに追加（ProjectSourceMembershipSheet.swift） | NavigationStack 画面 |  |  |  |
| 予定（CalendarEventSheet.swift） | NavigationStack 画面 |  |  |  |
| 人物（PeopleManagerSheet.swift, PeopleView.swift, PersonDetailView.swift） | NavigationStack 画面 |  |  |  |
| 人物を編集（PersonEditSheet.swift） | NavigationStack 画面 |  |  |  |
| 仕事・活動（OccupationSelectionView.swift） | NavigationStack 画面 |  |  |  |
| 会社テンプレート（CompanyTemplatesView.swift） | NavigationStack 画面 |  |  |  |
| 使うAI（AISettingsView.swift） | NavigationStack 画面 |  |  |  |
| 使うAIを選ぶ（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 保存した要約（SummaryHistoryDetailView.swift） | NavigationStack 画面 |  |  |  |
| 保存容量（StorageUsageView.swift） | NavigationStack 画面 |  |  |  |
| 元の会議（TaskMeetingPicker.swift） | NavigationStack 画面 |  |  |  |
| 共有からの取り込み（ShareInboxView.swift） | NavigationStack 画面 |  |  |  |
| 共有された記録（SharedRecordView.swift） | NavigationStack 画面 |  |  |  |
| 共有プロジェクト（SharedProjectView.swift） | NavigationStack 画面 |  |  |  |
| 写真を編集（PhotoEditorView.swift） | NavigationStack 画面 |  |  |  |
| 処理の状況（JobsStatusView.swift） | NavigationStack 画面 |  |  |  |
| 参加者（AddPeopleSheet.swift） | NavigationStack 画面 |  |  |  |
| 参考資料（ProjectSourcesView.swift） | NavigationStack 画面 |  |  |  |
| 名前を変更（ProjectChatRenameSheet.swift, RenameMeetingSheet.swift, RenameSpaceSheet.swift） | NavigationStack 画面 |  |  |  |
| 場所（JournalMapSheet.swift） | NavigationStack 画面 |  |  |  |
| 場所を追加（JournalPlacePicker.swift） | NavigationStack 画面 |  |  |  |
| 変更履歴（PageHistorySheet.swift） | NavigationStack 画面 |  |  |  |
| 変更案（RecordAIEditSheet.swift） | NavigationStack 画面 |  |  |  |
| 外部AIに共有（BridgeSharingView.swift） | NavigationStack 画面 |  |  |  |
| 外部レコーダーの状態（OmiPairingReviewView.swift） | NavigationStack 画面 |  |  |  |
| 字幕・動画を追加（VideoTranscriptImportSheet.swift） | NavigationStack 画面 |  |  |  |
| 定例会の保存先（AutoFilingOfferSheet.swift） | NavigationStack 画面 |  |  |  |
| 定例会を追加（AutoFilingSeriesPickerSheet.swift） | NavigationStack 画面 |  |  |  |
| 対象フォルダ（BridgeSharingView.swift） | NavigationStack 画面 |  |  |  |
| 常駐エージェント（ResidentAgentsView.swift） | NavigationStack 画面 |  |  |  |
| 投稿する項目（CommunitySubmissionPicker.swift） | NavigationStack 画面 |  |  |  |
| 抽出情報を確認（SummaryExtractionView.swift） | NavigationStack 画面 |  |  |  |
| 振り返り（JournalReviewView.swift） | NavigationStack 画面 |  |  |  |
| 接続のヘルプ（DeviceTroubleshootingView.swift） | NavigationStack 画面 |  |  |  |
| 文字起こし（SpeechRecognitionSettingsView.swift, TranscriptView.swift） | NavigationStack 画面 |  |  |  |
| 新しいノート（ProjectSourceAddSheet.swift） | NavigationStack 画面 |  |  |  |
| 新しいフォルダ（FolderCreationSheet.swift） | NavigationStack 画面 |  |  |  |
| 新規タスク（AddTaskView.swift） | NavigationStack 画面 |  |  |  |
| 最近削除した項目（ContentView.swift, RecentlyDeletedView.swift） | NavigationStack 画面 |  |  |  |
| 検索（SearchView.swift） | NavigationStack 画面 |  |  |  |
| 機能別AI（FeatureAIModelSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 決定事項と未解決（KnowledgeOverviewView.swift） | NavigationStack 画面 |  |  |  |
| 法人ライセンス（LicenseActivationView.swift） | NavigationStack 画面 |  |  |  |
| 添付資料（ConversationAttachmentView.swift） | NavigationStack 画面 |  |  |  |
| 用語集（GlossaryView.swift） | NavigationStack 画面 |  |  |  |
| 登録済みモデル（RegisteredLLMsView.swift） | NavigationStack 画面 |  |  |  |
| 目的と構成（PresentationPlanFields.swift） | NavigationStack 画面 |  |  |  |
| 移動（JournalMovementSheet.swift） | NavigationStack 画面 |  |  |  |
| 編集（KnowledgeCorrectionSheet.swift） | NavigationStack 画面 |  |  |  |
| 自分の声を登録（VoiceProfileView.swift） | NavigationStack 画面 |  |  |  |
| 自動追加ルール（FolderRulesView.swift） | NavigationStack 画面 |  |  |  |
| 表示するカレンダー（CalendarSelectionView.swift） | NavigationStack 画面 |  |  |  |
| 要点・決定事項（MeetingHighlightsEditor.swift） | NavigationStack 画面 |  |  |  |
| 要約する（SummaryGenerationSheet.swift） | NavigationStack 画面 |  |  |  |
| 要約の設定（SourceSummaryOptionsSheet.swift） | NavigationStack 画面 |  |  |  |
| 要約スタイル（SummaryStyleSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 要約テンプレート（SummaryTemplateMarketplaceView.swift） | NavigationStack 画面 |  |  |  |
| 要約履歴（SummaryHistoryView.swift） | NavigationStack 画面 |  |  |  |
| 記憶を編集（AIMemoryEditor.swift） | NavigationStack 画面 |  |  |  |
| 記録（LifeLogEntryDetailView.swift, MeetingDetailView.swift） | NavigationStack 画面 |  |  |  |
| 記録しない場所（ExcludedPlacesView.swift） | NavigationStack 画面 |  |  |  |
| 記録を編集（LifeLogEditSheet.swift） | NavigationStack 画面 |  |  |  |
| 話者を修正（SpeakerEditSheet.swift） | NavigationStack 画面 |  |  |  |
| 話者識別（SpeakerIdentificationSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 調査テーマ（ResearchWatchSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 資料（DocumentDetailView.swift, DocumentsView.swift） | NavigationStack 画面 |  |  |  |
| 資料を添付（ProjectNoteAttachSheet.swift, TaskDocumentPicker.swift） | NavigationStack 画面 |  |  |  |
| 質問履歴（AIHistoryDetailView.swift, AIHistoryView.swift） | NavigationStack 画面 |  |  |  |
| 録音デバイス（ExternalRecorderSettingsView.swift） | NavigationStack 画面 |  |  |  |
| 録音方法（RecordingMethodSheet.swift） | NavigationStack 画面 |  |  |  |
| 関連する人物（JournalPeopleFields.swift） | NavigationStack 画面 |  |  |  |
| 関連タスク（ProjectTasksView.swift） | NavigationStack 画面 |  |  |  |

## 全シート・フルスクリーン表示

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか |
|---|---|---|---|---|
| AIAnswerShareSheet | シート（SearchView.swift） |  |  |  |
| AIAnswerTextSelectionView | シート（AIResponseActionBar.swift） |  |  |  |
| AIChatAttachmentSheet | シート（AIComposerBar.swift） |  |  |  |
| AIChatModelSheet | シート（AIComposerBar.swift） |  |  |  |
| AIHistoryImportSheet | シート（SpaceDetailView.swift） |  |  |  |
| AIHistoryView | シート（SearchView.swift） |  |  |  |
| AIMemoryEditor | シート（AIMemoryView.swift） |  |  |  |
| AIPluginIconView | シート（ComposerMentionStrip.swift） |  |  |  |
| AIPluginSetupView | シート（QuickAIComposer.swift） |  |  |  |
| AIQuestionView | シート（ProjectSourceDetailView.swift, QuickAIComposer.swift, SpaceDetailView.swift） |  |  |  |
| AISettingsView | シート（AIAnswerActions.swift） |  |  |  |
| APIKeySheet | シート（AISettingsView.swift, RegisteredLLMEditor.swift, SpeechRecognitionSettingsView.swift） |  |  |  |
| ActiveCallView | フルスクリーン（RootTabView.swift） |  |  |  |
| ActivityView | シート（AIResponseActionBar.swift, DocumentDetailView.swift, HomeView.swift, LibraryCollectionView.swift, LibraryView.swift, MeetingDetailView.swift, MeetingSummaryPosterSheet.swift, SettingsBackupView.swift, SpaceDetailView.swift） |  |  |  |
| AddPeopleSheet | シート（MeetingDetailView.swift） |  |  |  |
| AddTaskView | シート（MeetingDetailView.swift, MeetingTasksSection.swift, TaskEditView.swift, TasksView.swift） |  |  |  |
| AgentTaskDraftEditor | シート（AgentTaskDraftList.swift） |  |  |  |
| ArtifactSourceDetailView | シート（AIMessageView.swift, ArtifactSourcesView.swift, DocumentDetailView.swift, PresentationQualityView.swift, RootTabView.swift, ThinkingTraceView.swift） |  |  |  |
| AuthView | シート / フルスクリーン（ContentView.swift, ProfileEditorView.swift） |  |  |  |
| AutoFilingOfferSheet | シート（RootTabView.swift） |  |  |  |
| AutoFilingSeriesPickerSheet | シート（FolderRulesView.swift） |  |  |  |
| BridgeSettingsView | シート（ContentView.swift） |  |  |  |
| BridgeSharingView | シート（ContentView.swift） |  |  |  |
| BulkSpacePickerSheet | シート（ProjectWorkspaceRow.swift） |  |  |  |
| CalendarConnectionSheet | シート（HomeView.swift） |  |  |  |
| CallSetupFlow | シート（RootTabView.swift） |  |  |  |
| CaptureMenuSheet | シート（RootTabView.swift） |  |  |  |
| CaptureSessionView | シート（ContentView.swift） |  |  |  |
| CloudShareSheet | シート（ContentView.swift） |  |  |  |
| CommunityAccountView | シート（CommunityCatalogView.swift, CommunityPostDetailView.swift, CommunityPublishSheet.swift） |  |  |  |
| CommunityPostDetailView | シート（CommunityCatalogView.swift） |  |  |  |
| CommunityPublishSheet | シート（CommunitySubmissionPicker.swift, SkillDetailView.swift, SummaryTemplateDetailView.swift） |  |  |  |
| ComposerDraftRecoveryView | シート（ComposerDraftRecoveryPrompt.swift） |  |  |  |
| ConnectorDetailSheet | シート（ConnectorHubView.swift） |  |  |  |
| ConnectorHubView | シート（AIComposerBar.swift） |  |  |  |
| ConversationAttachmentView | シート（AIMessageView.swift） |  |  |  |
| DialerView | シート（RootTabView.swift） |  |  |  |
| DocumentDetailView | シート（AIAnswerActions.swift, AIMessageView.swift, JournalReviewView.swift, TaskEditView.swift） |  |  |  |
| DocumentEditSheet | シート（DocumentDetailView.swift, DocumentsView.swift, LibraryView.swift, SpaceDetailView.swift） |  |  |  |
| DocumentSpacePickerSheet | シート（DocumentDetailView.swift） |  |  |  |
| FileCreationSheet | シート（RootTabView.swift） |  |  |  |
| FolderBulkMoveSheet | シート（LibraryView.swift） |  |  |  |
| FolderCreationSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  |
| FolderIconPickerSheet | シート（SpaceDetailView.swift） |  |  |  |
| FolderPickerSheet | シート（HomeView.swift, LibraryCollectionView.swift, LibraryView.swift, MeetingDetailView.swift, SpaceDetailView.swift） |  |  |  |
| FolderSelectionSheet | シート（SpaceDetailView.swift） |  |  |  |
| GlossaryMailSuggestionsView | シート（GlossaryView.swift） |  |  |  |
| IntelligenceMotionLab | フルスクリーン（ContentView.swift） |  |  |  |
| JournalMapPreview | シート（JournalPlaceField.swift） |  |  |  |
| JournalReviewView | シート（JournalSummaryView.swift） |  |  |  |
| KnowledgeCorrectionSheet | シート（KnowledgeItemDetailView.swift） |  |  |  |
| KnowledgeItemDetailView | シート（KnowledgeLedgerView.swift, KnowledgeOverviewView.swift） |  |  |  |
| KnowledgeLedgerView | シート（KnowledgeOverviewView.swift） |  |  |  |
| KnowledgeOverviewView | シート（SpaceDetailView.swift） |  |  |  |
| LegalDocumentView | フルスクリーン（AuthView.swift, ContentView.swift） |  |  |  |
| LicenseActivationView | シート（PaywallView.swift） |  |  |  |
| LifeLogCreationSheet | シート（JournalSummaryView.swift） |  |  |  |
| LifeLogEditSheet | シート（LifeLogEntryDetailView.swift） |  |  |  |
| LifeLogEntryDetailView | シート（JournalArchiveView.swift, JournalMovementSheet.swift, PersonDetailView.swift） |  |  |  |
| LifeLogPhotoViewer | フルスクリーン（LifeLogEntryDetailView.swift） |  |  |  |
| MCPServerEditor | シート（MCPServersView.swift, MCPServiceSettingsView.swift） |  |  |  |
| MailComposer | シート（MailDraftSheet.swift） |  |  |  |
| MailDraftSheet | シート（MailDraftsView.swift, NativeAIInterfaceView.swift, RootTabView.swift） |  |  |  |
| MarketplaceDetailSheet | フルスクリーン（MarketplaceItemLink.swift, MarketplaceListRow.swift） |  |  |  |
| MeetingDetailView | シート（JournalSummaryView.swift） |  |  |  |
| MeetingHighlightsEditor | シート（MeetingDetailView.swift, SummaryExtractionView.swift） |  |  |  |
| MeetingInfographicGenerationSheet | シート（MeetingSummaryPosterEntry.swift） |  |  |  |
| MeetingSummaryPosterSheet | シート（MeetingSummaryPosterEntry.swift） |  |  |  |
| MoveFolderSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  |
| OmiDeviceDetailView | フルスクリーン（ContentView.swift, ExternalRecorderSettingsView.swift） |  |  |  |
| OmiPairingView | シート / フルスクリーン（ContentView.swift, OmiPairingReviewView.swift, RootTabView.swift） |  |  |  |
| PDFSourcePartitionSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| PageHistorySheet | シート（DocumentDetailView.swift） |  |  |  |
| PageRevisionPreview | シート（PageHistorySheet.swift） |  |  |  |
| PaywallView | シート（ContentView.swift, ProfileEditorView.swift, WorkspaceSettingsView.swift） |  |  |  |
| PeopleManagerSheet | シート（PeopleView.swift） |  |  |  |
| PersonEditSheet | シート（PeopleManagerSheet.swift, PersonDetailView.swift） |  |  |  |
| PhotoEditorView | シート（AIComposerBar.swift, LifeLogCreationSheet.swift, MeetingNotesContent.swift, PeopleManagerSheet.swift, ProfileEditorView.swift） |  |  |  |
| PresentationEditorView | シート（DocumentDetailView.swift） |  |  |  |
| ProjectChatRenameSheet | シート（ProjectChatView.swift, SpaceDetailView.swift） |  |  |  |
| ProjectFilePickerSheet | シート（ProjectSourceAddSheet.swift, ProjectSourceIntakeSheet.swift, SpaceDetailView.swift） |  |  |  |
| ProjectNoteAttachSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| ProjectNoteEditSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| ProjectPhotoViewer | シート（ProjectChatView.swift, ProjectPhotoGrid.swift, SourceCitationList.swift） |  |  |  |
| ProjectSourceAddSheet | シート（ProjectSourceIntakeSheet.swift, RootTabView.swift） |  |  |  |
| ProjectSourceIntakeSheet | シート（SpaceDetailView.swift） |  |  |  |
| ProjectSourceMembershipSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| ProjectSourcePrivacySheet | シート（ProjectSourceDetailView.swift, SourceSummaryOptionsSheet.swift） |  |  |  |
| RecentlyDeletedView | シート（ContentView.swift） |  |  |  |
| RecordAIEditSheet | シート（RecordAIEditComposer.swift） |  |  |  |
| RecordDiscardAlert | フルスクリーン（CaptureSessionView.swift） |  |  |  |
| RecordPrivacySettingsView | シート（LifeLogEntryDetailView.swift, MeetingDetailView.swift, PersonDetailView.swift, SummaryGenerationSheet.swift, TaskEditView.swift） |  |  |  |
| RecordingMethodSheet | シート（UpcomingEventsRow.swift） |  |  |  |
| RegisteredLLMEditor | シート（RegisteredLLMsView.swift） |  |  |  |
| RenameMeetingSheet | シート（HomeView.swift, MeetingDetailView.swift） |  |  |  |
| RenameSpaceSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  |
| ResidentAgentEditor | シート（ResidentAgentsView.swift） |  |  |  |
| SettingsView | シート（ContentView.swift） |  |  |  |
| SkillEditorView | シート（AIAnswerActions.swift, MarketplaceCreationMenu.swift, SkillDetailView.swift, SkillsView.swift） |  |  |  |
| SourceSummaryOptionsSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| SpeakerEditSheet | シート（MeetingTranscriptContent.swift） |  |  |  |
| SummaryExtractionView | シート（MeetingDetailView.swift） |  |  |  |
| SummaryFactEditor | シート（SummaryExtractionView.swift） |  |  |  |
| SummaryGenerationSheet | シート（JobsStatusView.swift, MeetingDetailView.swift） |  |  |  |
| SummaryTemplateEditor | シート（MarketplaceCreationMenu.swift, SummaryTemplateDetailView.swift, SummaryTemplateMarketplaceView.swift） |  |  |  |
| TaskDocumentPicker | シート（TaskEditView.swift） |  |  |  |
| TaskEditView | シート（AIMessageView.swift, MeetingTasksSection.swift, PersonDetailView.swift, ProjectChatView.swift, ProjectTasksView.swift, TaskEditView.swift, TasksView.swift） |  |  |  |
| TaskMeetingPicker | シート（TaskEditView.swift） |  |  |  |
| TeamCreateSheet | シート（RootTabView.swift, WorkspaceSettingsView.swift） |  |  |  |
| TeamJoinSheet | シート（RootTabView.swift, WorkspaceSettingsView.swift） |  |  |  |
| ToolbarIconButton | シート（BridgeSettingsView.swift, RootTabView.swift） |  |  |  |
| VideoTranscriptImportSheet | シート（ProjectSourceDetailView.swift） |  |  |  |
| WebResearchSaveSheet | シート（AIMessageView.swift, WebResearchDetailView.swift） |  |  |  |
| WebhookEditor | シート（WebhookSettingsView.swift） |  |  |  |

## 対象外（DEBUG・検証用）

`*ExampleView`, `BrandLab*`, `StateGalleryView`, `MotionLoadingGalleryView`, `PerformanceLogView`, `SummaryDiagnosticsView`, `DesignSystemReviewView`, `*OperationCheckView`, `*EvidenceCheckView`, `DebugUIPreview` 配下の確認用画面。
