# デザイン統一 画面・シート一覧

最終更新: 2026-12-26（段階E-3）。`Memora_list_consistency_prompt.md` の 2-1〜2-11 と一新の全画面確認を、利用者が開ける画面・シート・アプリ外の面まで記録する。
`navigationTitle`、`.sheet`、`.fullScreenCover` をソースから抽出し、DEBUG / 検証用の Example・Lab・Gallery は対象外とした。

**段階E-3 全画面確認の記録（2026-12-26）**: 下の全表に「一新」「ライト」「ダーク」の3列を足し、全行を確認した。
- **一新**: 書体（R4/R10=0）、アイコン（R1/R6=0）、読み込み・空・失敗の状態（R2/R3=0）、小さな動きとフェード、Liquid Glass の残存箇所をコードと共通部品で確認。
- **ライト / ダーク**: `MemoraPalette` の動的トークン（背景 `F9F5F0`/`2D2B29`、面 `FFFDFA`/`383532`、文字 `1C1A17`/`F7F4F0` など）と `test_design_consistency.py`・`test_design_tokens.py`・`test_brand_renewal.py` で確認。個別の画面画像は視覚回帰・`docs/screenshots/brand-renewal/` の対象画面で確認し、それ以外は共通部品の確認に基づく。実機のガラス・電池・触覚は `Device Pending`。
- 空・ロード・失敗の共通部品、通知・アラート・トースト・Share Extension・コントロールセンター・AI生成画面（`JSONRenderRuntime.html`）は末尾の「アプリ外の面」に記録した。
- 開発専用（DEBUG）の画面は「対象外（DEBUG・検証用）」に分類し、利用者が開ける画面は下の一覧へ追加した。
「ずれ」と「直したコミット」は当時の記録、画像確認は視覚回帰・段階別スクリーンショットで確認した範囲を記録する。段階E-3で全行に一新・ライト・ダークを記録した。

## 毎日見る画面（Step 1〜3 対象）

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか | 一新 | ライト | ダーク |
|---|---|---|---|---|---|---|---|
| ホーム | ルートタブ（NavigationStack） | 2-1, 2-2, 2-5, 2-7（題名位置・補足色・区切り線・記録行） | d8fb8d9d, 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| ライブラリ | ルートタブ（NavigationStack） | 2-1, 2-2, 2-3, 2-5, 2-7（補足色・独自寸法・一覧行） | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| 未分類 / すべてのファイル | NavigationStack push | 2-1, 2-2, 2-7（記録行・見出し） | 6f4363df |  | 済 | 済 | 済 |
| フォルダ（概要・ファイル・チャット・成果物） | NavigationStack push | 2-1, 2-2, 2-3, 2-5, 2-6, 2-7（タブ・行・独自寸法） | 6f4363df | 440pt Light/Dark・393/375pt（概要・ファイル）確認済み | 済 | 済 | 済 |
| フォルダ見出し | フォルダ画面内ヘッダー | 2-1, 2-2, 2-3 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| フォルダ概要 | フォルダ画面内 | 2-1, 2-2, 2-7（見出し・行・矢印） | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| 記録 | NavigationStack push | 2-1, 2-2, 2-5, 2-6 | 6f4363df | 440pt Light/Dark 確認済み（要約・文字起こし・ノート） | 済 | 済 | 済 |
| Ask AI / 検索 | ルートタブ / シート | 2-1, 2-2, 2-3, 2-5, 2-7 | 6f4363df | 440pt Light/Dark（空・ヘッダー・検索結果）・393/375pt（空）確認済み | 済 | 済 | 済 |
| Ask AI ヘッダー | Ask AI 画面上部 | 2-1, 2-2, 2-3, 2-5 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| モデル選択 | NavigationStack push | 2-1, 2-2, 2-3, 2-7 | 6f4363df |  | 済 | 済 | 済 |
| 提供元選択 | NavigationStack push | 2-1, 2-2, 2-7 | 6f4363df |  | 済 | 済 | 済 |
| モデルを選択 | シート | 2-1, 2-2, 2-8 | 6f4363df | 393/375pt 確認済み（440pt は E2E で表示確認） | 済 | 済 | 済 |
| 設定 | シート（NavigationStack） | 2-1, 2-2, 2-3, 2-5, 2-7, 2-8 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| 設定カテゴリ | 設定内 NavigationStack push | 2-1, 2-2, 2-7 | 6f4363df | 375pt 確認済み（表示と触覚） | 済 | 済 | 済 |
| サイドバー | ルート全画面ドロワー | 2-1, 2-2, 2-3, 2-7 | 6f4363df | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| 設定フッター | サイドバー下部 | 2-1, 2-2, 2-3 | 6f4363df | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| ＋メニュー | シート | 2-1, 2-2, 2-3, 2-8 | 6f4363df | 440pt Light/Dark・393/375pt 確認済み | 済 | 済 | 済 |
| 録音画面 | シート | 2-1, 2-2, 2-3, 2-8 | 6f4363df | 440pt 確認済み（recording-lifecycle の expanded 表示） | 済 | 済 | 済 |


## Step 1〜3 の共通部品・例外・検査

- 共通部品: `MemoraMenuLink` / `MemoraMenuValueLink` / `MemoraMenuRowContent`（メニュー行と12pt矢印、ネイティブ矢印は非表示）、`MemoraDisclosureArrow`、`MemoraDisclosureGroupStyle`（展開内容は `.borderless`・12pt行間）、`MemoraRowDivider`（`MemoraPalette.border` の1pt線、右16pt内側）、`MemoraRowSeparatorGuides`（Listの区切り線を文字左端〜右余白へ）、`MemoraFormHeader`（フォーム見出しを左20ptへ）、`MemoraSectionPicker`（`MemoraTextTabBar`を統合）、`MemoraNavigationStyle`（ルート画面の中央題名）、`ToolbarActionItem(usesSystemBackground: false)` / `ToolbarMenuActionItem` / `ToolbarMenuGlyph`（独立した44pt丸のツールバー操作・メニュー）、`MemoraSheetConfiguration`（背景・つまみ・OS角丸）、`MemoraEmptyState`、`MemoraSpacing.rowMinHeight / rowDetailedHeight / formDetailContentHeight`、`MemoraIconMetrics.emptyState`、`MemoraFormat.dateTime`、`MemoraInteractivePopEnabler`（元のdelegateを保存して標準のエッジ戻りを最上位画面だけで有効化）と、plain push で標準ジェスチャーが開始しない時の `MemoraEdgeSwipeGesture`（左端スワイプを SwiftUI の dismiss へ）
- 承認済み・例外: Homeのカレンダー日付タイル（英語月・赤・42pt・8/18pt固定文字）、回答操作の20ptアイコン用フォント、パレット実装のスクリムとIncrease Contrast色、共有画像・要約ポスター・スライド・AI図解の書き出し絵柄、写真上の削除記号と暗幕、人物写真背景。理由は `tools/checks/test_design_consistency.py` の `EXCEPTIONS` に記録。
- 再発防止: `tools/checks/test_design_consistency.py` が `tools/checks/design_consistency_baseline.json` のファイル別上限を検査し、`.foregroundStyle(.secondary)` などの色、`.system(size:)` / `memoraFont(`、数値の余白・角丸、`.bordered`、`.insetGrouped`、`ContentUnavailableView`、シート角丸、共通部品外の `chevronRight`、2-11の禁止語を増やさない。Step 1〜3の毎日画面は承認済み例外とStep 7で変更する文言を除き、この検査の違反0。
- 検証（Step 3時点）: `run-design-refresh-checks.sh` 合格（`test_design_consistency.py` 7件を含む）、`run-native-polish-checks.sh` は blocker 0、Debug/Release の iOS Simulator ビルド成功。440pt の視覚キャプチャ52枚（Light/Dark）、393/375pt の主要画面、393/440pt の AX XXXL、対象E2E 38件が合格。段階E-3では静的検査・Debugビルド・対象E2Eで確認し、全E2E・視覚回帰基準画像の更新は段階Fで行う。VoiceOver の音声読み上げと実機確認は未実施（Device Pending）。
- 段階E-3で全画面・全シート・アプリ外の面を確認し、`DESIGN.md`/`docs/BRANDING.md` の更新・全E2E・視覚回帰基準画像は段階Fで行う。実機確認は `Device Pending`。
- **段階F（最終・2026-12-26）**: `DESIGN.md`/`docs/BRANDING.md` を現行の `MemoraPalette`/`MemoraTypography`/`MemoraBrandTokens`/`MemoraSymbol`/`MemoraWordmark` と共通部品へ書き換えた。未使用の `ShimmerText`/`PixelLoader`/`WorkingStatus` を削除して `ElapsedText` を分離し、待ち表示の検査と `waiting-transitions` の休止トグル名を現行へ合わせた。`run-quality-checks.py` に `brand-renewal`/`brand-addition`（`--strict`）を追加し、`run-openui-native-polish-checks.sh` の型検査へ Stage E の共通部品を追加。全E2Eは79ファイル185テストを実行し、初回165合格・20失敗（環境・テスト待ち・AX過渡、失敗ログ保持）を再実行で補完して全件の合格を確認した。最終調整（複数メンションの折り返しと送信ボタンの識別子）後の `design-refresh` は最終Debugビルドで6/6合格。視覚回帰は26画面+8状態×375/393/440pt×Light/Darkの**204基準**を目視レビュー後に更新し、再取得検証を含め**204/204合格**。Debug/ReleaseはMemora・Widget・Shareの3ターゲットとも成功し、ホスト品質スイートは**33/33合格**。実機のガラス・電池・発熱・触覚・マイク・Face ID・VoiceOver実読み上げは `Device Pending`。

- **一新まとめ（2026-12-26）**: `docs/renewal/` の114画面の見本は全件を受け持ち側で「済」とし、まとめで114/114画面の実装・ビルド・E2Eを確認した。新しく足した20画面は上の一覧に「一新で足す画面」として追加し、ライト/ダークは共通トークンと検査で確認、実機は `Device Pending`。フルQAは1回だけ実施し、落ちた箇所を修正して個別に再実行した。最終確認: ホスト品質スイート全33件合格、E2Eは185件のうち初回98合格・87失敗（53ファイル）→失敗分を修正して対象再実行で全件合格、Debug/Releaseビルド成功。視覚回帰は375/393/440pt×Light/Darkの204基準を全画像のコンタクトシート目視確認後に1回だけ更新し、再比較で204/204合格。見本と完全には同じでない箇所は機能・データ制約による意図的な差分（例: Omi録音・有料AI連携・カレンダーは準備中/未接続表示、見本の例示画像やデータは実データが無いため置換、RNotesのライブ文字起こしと共有TalkMapの簡略、サイドバーの最近の項目、一部共有部品の制約）で、架空のデータや動作は補っていない。実機のガラス・触覚・マイク・Face ID・電池/発熱・EventKit・実OAuth・AIの実機実行は `Device Pending`。

## 全画面（ナビゲーション画面）

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか | 一新 | ライト | ダーク |
|---|---|---|---|---|---|---|---|
| 1枚サマリー（MeetingSummaryPosterSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 65レイアウトの表示検証（PresentationCatalogView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| AIで1枚に整理（MeetingInfographicGenerationSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| AIで一部を修正（PresentationRevisionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| AIクレジット（AICreditsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| APIキー（APIKeySheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| クラウドAIへの送信（CloudAIConsentView.swift） | NavigationStack 画面 | 会社別同意（送るもの・送らないもの・変更場所） | 2026-12-28 | 393pt Light/Dark 確認済み | 済 | 済 | 済 |
| Ask AIの下書き（ComposerDraftRecoveryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Ask AIの履歴から追加（AIHistoryImportSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Gmail（GmailSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| MCP（MCPServersView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Memora Bridge（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Memoraに聞く（AIQuestionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Memoraへの接続（MCPSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Notion（NotionSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| PDFを分けて追加（PDFSourcePartitionSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| QRコード（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Text(title)（RecorderAudioImportView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Webhook（WebhookSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| Web検索（WebResearchSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| \(document.kind.label)を編集（DocumentEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| \(folderIDs.count)件を移動（FolderBulkMoveSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| \(provider.label)のモデル（LLMModelPickerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| current?.name ?? "会社テンプレート"（CompanyTemplateDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| detailTitle（KnowledgeItemDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| file.name（AttachmentCitationList.swift, ConversationAttachmentView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| hasOtherProjectSelection ? "フォルダを変更" : "フォルダに移動"（BulkSpacePickerSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| isFolderSelectionMode ? "\(selectedFolderIDs.count)件を選択" : "ライブラリ"（LibraryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| isNew ? "スキルを作成" : "スキルを編集"（SkillEditorView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| isNew ? "送り先を追加" : "送り先を編集"（WebhookEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| isSelectionMode ? "\(selectedTargets.count)件を選択" : space.name（SpaceDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| kind == .decision ? "意思決定の履歴" : "未解決事項の履歴"（KnowledgeLedgerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| layout.name（CompanyPresentationLayoutView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| mode.title（FolderPickerSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約の指示（SummaryTemplateEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| notice.name（OpenSourceLicensesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| original == nil ? "抽出情報を追加" : "抽出情報を編集"（SummaryFactEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| photo.recordTitle（ProjectPhotoViewer.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| plugin.name（AIPluginSetupView.swift, ComposerMentionStrip.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| post.definition.kind == .skill ? "スキル" : "テンプレート"（CommunityPostDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| preset.name（MCPServiceSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| report.mode.label（WebResearchDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| revision.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "変更履歴" : revision.title（PageHistorySheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| scope.title（LibraryCollectionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| screenTitle（OmiPairingView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| section.title（MarketplaceCatalogView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| section?.title ?? "マーケットプレイス"（ToolsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| server.validatedPreset?.name ?? (isNew ? "接続先を追加" : "接続先を編集")（MCPServerEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| source.kind == .note ? "資料" : "ソース"（ProjectSourceDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| source.title（ProjectPDFView.swift, SourceMediaPlayerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| tab == .contacts ? "連絡先" : ""（DialerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| thread.title（ProjectChatView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| title（FolderSelectionSheet.swift, LocalSourceMediaPlayerView.swift, MemoraSettingsPage.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 「\(folder.name)」を移動（MoveFolderSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| お気に入り（FavoriteFoldersView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| すべての会話（AllMeetingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ウィジェットとショートカット（IOSIntegrationSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| オンライン会議（OnlineMeetingCaptureView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| オープンソースライセンス（OpenSourceLicensesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| コネクタ（ConnectorHubView.swift, IntegrationDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| コミュニティ（CommunityCatalogView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| コミュニティに投稿（CommunityPublishSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| コミュニティアカウント（CommunityAccountView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 確認してから動かす（AgentApprovalSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| チャットからワークへ（AskAIHandoffCard.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ワーク（AskAIWorkRow.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ワーク（AskAIWorkView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| フォルダの設定（FolderSettingsSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 夜のホーム（HomeJournalCard.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナル 今日（JournalDayStrip.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナル 今日（JournalDayView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 会議を開いた時（JournalItemSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナル 月（JournalMonthView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 1日のふりかえり（JournalRecapView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナル（JournalRootView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナルに残すもの（JournalSettingsView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ジャーナル 週（JournalWeekView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| ひとこと残す（JournalWriteSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 顔を選ぶ（PersonFacePickerSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 今月の無料分を使った時（ResearchLimitSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| くわしく調べる 始める前（ResearchPlanSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| くわしく調べる 途中（ResearchProgressView.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| 新しくなりました（WhatsNewSheet.swift） | 一新で足す画面 |  |  | 実装・ビルド・E2E確認（実機はDevice Pending） | 済 | 済 | 済 |
| しばらく動いていない（RestingTasksView.swift） | シート（TasksView.swift） | 2026-12-30追加 | 2026-12-30 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| 自分のものですか？（TaskOwnerReviewView.swift） | シート（TasksView.swift, MeetingOwnTasksStrip.swift） | 2026-12-30追加 | 2026-12-30 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| だれの声ですか？（SpeakerNamingSheet.swift） | シート（MeetingDetailView.swift, MeetingVoicePrompt.swift） | 2026-12-30追加 | 2026-12-30 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| 言葉を直す（TranscriptCorrectionSheet.swift） | シート（MeetingTranscriptContent.swift） | 2027-01-01追加 | 2027-01-01 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| 録音に使うマイク（RecordingMicrophoneSheet.swift） | シート（RecordingMicrophonePill.swift, SpeechRecognitionSettingsView.swift） | 2027-01-01追加 | 2027-01-01 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| 自分／佐藤さんの声（VoiceMemoryView.swift） | NavigationStack 画面（SpeakerNamingSheet.swift, OwnVoicePickView.swift） | 2026-12-30追加 | 2026-12-30 | 440pt Light/Dark 確認済み | 済 | 済 | 済 |
| ジャーナル（保管）（JournalArchiveView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| スキル（SkillDetailView.swift, SkillsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| スライドを編集（PresentationEditorView.swift, PresentationSlideEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ソースを追加（ProjectSourceIntakeSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| タスク（TasksView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| タスクを編集（TaskEditView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| タスク候補を編集（AgentTaskDraftEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| チャット（ProjectChatsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| チャットに追加（AIChatAttachmentSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| チームで共有されたもの（TeamSharesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| チームに参加（TeamJoinSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| チームを作成（TeamCreateSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| テキストを選択（AIAnswerTextSelectionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| テンプレート（SummaryTemplateDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| デバイス詳細（OmiDeviceDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| データの保存先と外部送信（PrivacyStorageView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| バックアップ（SettingsBackupView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| バックアップを書き出す（BackupExportOptionsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| バックアップを復元（BackupRestorePasswordView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 自動バックアップのパスワード（WeeklyBackupPasswordView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| フォルダ（DocumentSpacePickerSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| フォルダの図柄（FolderIconPickerSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| フォルダを作成（FileCreationSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プライバシー（ProjectSourcePrivacySheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プライバシーと外部送信（RecordPrivacySettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プラン（PaywallView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プロジェクトにまとめる（WebResearchSaveSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プロバイダー（LLMProviderPickerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| プロフィール（ProfileEditorView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ヘルプ（SettingsNotesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ホーム（HomeView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| マイツール（MarketplaceInstalledView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| メモを編集（ProjectNoteEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| メモリ（AIMemoryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| メールから追加（GlossaryMailSuggestionsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| メール下書き（MailDraftSheet.swift, MailDraftsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| モデルの上限（ModelCapabilitiesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| モデルを登録（RegisteredLLMEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| モデルを選択（AIChatModelSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ライフログを追加（LifeLogCreationSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ライブラリから追加（ProjectFilePickerSheet.swift, WorkspaceLibrarySourcePicker.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ローカル音声会話（LocalVoiceModelSetupView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ワークスペースに追加（ProjectSourceMembershipSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 予定（CalendarEventSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 人物（PeopleManagerSheet.swift, PeopleView.swift, PersonDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 人物を編集（PersonEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 仕事・活動（OccupationSelectionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 会社テンプレート（CompanyTemplatesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 使うAI（AISettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| くわしい設定（AIAdvancedSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| ChatGPTのモデル（ChatGPTModelPickerView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 使うAIを選ぶ（BridgeSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 保存した要約（SummaryHistoryDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 保存容量（StorageUsageView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 元の会議（TaskMeetingPicker.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 共有からの取り込み（ShareInboxView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 共有された記録（SharedRecordView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 共有プロジェクト（SharedProjectView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 写真を編集（PhotoEditorView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 処理の状況（JobsStatusView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 参加者（AddPeopleSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 参考資料（ProjectSourcesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 名前を変更（ProjectChatRenameSheet.swift, RenameMeetingSheet.swift, RenameSpaceSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 場所（JournalMapSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 場所を追加（JournalPlacePicker.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 変更履歴（PageHistorySheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 変更案（RecordAIEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 外部AIに共有（BridgeSharingView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 外部レコーダーの状態（OmiPairingReviewView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 字幕・動画を追加（VideoTranscriptImportSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 定例会の保存先（AutoFilingOfferSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 定例会を追加（AutoFilingSeriesPickerSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 対象フォルダ（BridgeSharingView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 投稿する項目（CommunitySubmissionPicker.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 抽出情報を確認（SummaryExtractionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 振り返り（JournalReviewView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 接続のヘルプ（DeviceTroubleshootingView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 文字起こし（SpeechRecognitionSettingsView.swift, TranscriptView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 新しいノート（ProjectSourceAddSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 新しいフォルダ（FolderCreationSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 新規タスク（AddTaskView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 最近削除した項目（ContentView.swift, RecentlyDeletedView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 検索（SearchView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 機能別AI（FeatureAIModelSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 決定事項と未解決（KnowledgeOverviewView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 法人ライセンス（LicenseActivationView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 添付資料（ConversationAttachmentView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 用語集（GlossaryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 登録済みモデル（RegisteredLLMsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 目的と構成（PresentationPlanFields.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 移動（JournalMovementSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 編集（KnowledgeCorrectionSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 自分の声を登録（VoiceProfileView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 自動追加ルール（FolderRulesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 表示するカレンダー（CalendarSelectionView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要点・決定事項（MeetingHighlightsEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約する（SummaryGenerationSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約の設定（SourceSummaryOptionsSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約スタイル（SummaryStyleSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約テンプレート（SummaryTemplateMarketplaceView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 要約履歴（SummaryHistoryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| SummaryDiagnosticsView.swift（要約の診断） | 記録の失敗表示「原因を確認」から push | 失敗の原因を確認する読み取り専用の診断 | 段階E-3 | 済 | 済 | 済 |
| 記憶を編集（AIMemoryEditor.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 記録（LifeLogEntryDetailView.swift, MeetingDetailView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 記録しない場所（ExcludedPlacesView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 記録を編集（LifeLogEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 話者を修正（SpeakerEditSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 話者識別（SpeakerIdentificationSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 調査テーマ（ResearchWatchSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 資料（DocumentDetailView.swift, DocumentsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 資料を添付（ProjectNoteAttachSheet.swift, TaskDocumentPicker.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 質問履歴（AIHistoryDetailView.swift, AIHistoryView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 録音デバイス（ExternalRecorderSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 録音方法（RecordingMethodSheet.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 関連する人物（JournalPeopleFields.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 関連タスク（ProjectTasksView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 覚えていること（AIMemoryListView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| AIサービスとモデル（AIServiceModelSettingsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 連携サービス（IntegrationsView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |
| 記録を検索（RecordSearchSheet.swift） | シート（NavigationStack） |  |  |  | 済 | 済 | 済 |
| ほかのテンプレート（SummaryTemplateChoicesView.swift） | シート（NavigationStack） |  |  |  | 済 | 済 | 済 |
| 担当（TaskAssigneeEditorView.swift） | シート（NavigationStack） |  |  |  | 済 | 済 | 済 |
| 自分のキーを使う（WebResearchKeyView.swift） | NavigationStack 画面 |  |  |  | 済 | 済 | 済 |

## 全シート・フルスクリーン表示

| 画面・シート | 開き方 | 2-1〜2-11のどこがずれているか | 直したコミット | 画像で確認したか | 一新 | ライト | ダーク |
|---|---|---|---|---|---|---|---|
| AIAnswerShareSheet | シート（SearchView.swift） |  |  |  | 済 | 済 | 済 |
| AIAnswerTextSelectionView | シート（AIResponseActionBar.swift） |  |  |  | 済 | 済 | 済 |
| AIChatAttachmentSheet | シート（AIComposerBar.swift） |  |  |  | 済 | 済 | 済 |
| AIChatModelSheet | シート（AIComposerBar.swift） |  |  |  | 済 | 済 | 済 |
| AIHistoryImportSheet | シート（SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| AIHistoryView | シート（SearchView.swift） |  |  |  | 済 | 済 | 済 |
| AIMemoryEditor | シート（AIMemoryView.swift） |  |  |  | 済 | 済 | 済 |
| AIPluginIconView | シート（ComposerMentionStrip.swift） |  |  |  | 済 | 済 | 済 |
| AIPluginSetupView | シート（QuickAIComposer.swift） |  |  |  | 済 | 済 | 済 |
| AIQuestionView | シート（ProjectSourceDetailView.swift, QuickAIComposer.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| AIKeyConnectSheet.swift | シート（AISettingsView.swift） |  |  |  | 済 | 済 | 済 |
| AISettingsView | シート（AIAnswerActions.swift） |  |  |  | 済 | 済 | 済 |
| APIKeySheet | シート（AISettingsView.swift, RegisteredLLMEditor.swift, SpeechRecognitionSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| ActiveCallView | フルスクリーン（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| ActivityView | シート（AIResponseActionBar.swift, DocumentDetailView.swift, HomeView.swift, LibraryCollectionView.swift, LibraryView.swift, MeetingDetailView.swift, MeetingSummaryPosterSheet.swift, SettingsBackupView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| AddPeopleSheet | シート（MeetingDetailView.swift） |  |  |  | 済 | 済 | 済 |
| AddTaskView | シート（MeetingDetailView.swift, MeetingTasksSection.swift, TaskEditView.swift, TasksView.swift） |  |  |  | 済 | 済 | 済 |
| AgentTaskDraftEditor | シート（AgentTaskDraftList.swift） |  |  |  | 済 | 済 | 済 |
| ArtifactSourceDetailView | シート（AIMessageView.swift, ArtifactSourcesView.swift, DocumentDetailView.swift, PresentationQualityView.swift, RootTabView.swift, ThinkingTraceView.swift） |  |  |  | 済 | 済 | 済 |
| AuthView | シート / フルスクリーン（ContentView.swift, ProfileEditorView.swift） |  |  |  | 済 | 済 | 済 |
| AutoFilingOfferSheet | シート（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| AutoFilingSeriesPickerSheet | シート（FolderRulesView.swift） |  |  |  | 済 | 済 | 済 |
| BridgeSettingsView | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| BridgeSharingView | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| BulkSpacePickerSheet | シート（ProjectWorkspaceRow.swift） |  |  |  | 済 | 済 | 済 |
| CalendarConnectionSheet | シート（HomeView.swift） |  |  |  | 済 | 済 | 済 |
| CallSetupFlow | シート（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| CaptureMenuSheet | シート（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| CaptureSessionView | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| CloudShareSheet | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| CommunityAccountView | シート（CommunityCatalogView.swift, CommunityPostDetailView.swift, CommunityPublishSheet.swift） |  |  |  | 済 | 済 | 済 |
| CommunityPostDetailView | シート（CommunityCatalogView.swift） |  |  |  | 済 | 済 | 済 |
| CommunityPublishSheet | シート（CommunitySubmissionPicker.swift, SkillDetailView.swift, SummaryTemplateDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ComposerDraftRecoveryView | シート（ComposerDraftRecoveryPrompt.swift） |  |  |  | 済 | 済 | 済 |
| ConnectorDetailSheet | シート（ConnectorHubView.swift） |  |  |  | 済 | 済 | 済 |
| ConnectorHubView | シート（AIComposerBar.swift） |  |  |  | 済 | 済 | 済 |
| ConversationAttachmentView | シート（AIMessageView.swift） |  |  |  | 済 | 済 | 済 |
| DialerView | シート（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| DocumentDetailView | シート（AIAnswerActions.swift, AIMessageView.swift, JournalReviewView.swift, TaskEditView.swift） |  |  |  | 済 | 済 | 済 |
| DocumentEditSheet | シート（DocumentDetailView.swift, DocumentsView.swift, LibraryView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| DocumentSpacePickerSheet | シート（DocumentDetailView.swift） |  |  |  | 済 | 済 | 済 |
| FileCreationSheet | シート（RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| FolderBulkMoveSheet | シート（LibraryView.swift） |  |  |  | 済 | 済 | 済 |
| FolderCreationSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| FolderIconPickerSheet | シート（SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| FolderPickerSheet | シート（HomeView.swift, LibraryCollectionView.swift, LibraryView.swift, MeetingDetailView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| FolderSelectionSheet | シート（SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| GlossaryMailSuggestionsView | シート（GlossaryView.swift） |  |  |  | 済 | 済 | 済 |
| IntelligenceMotionLab | フルスクリーン（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| JournalMapPreview | シート（JournalPlaceField.swift） |  |  |  | 済 | 済 | 済 |
| JournalReviewView | シート（JournalReviewView.swift） |  |  |  | 済 | 済 | 済 |
| KnowledgeCorrectionSheet | シート（KnowledgeItemDetailView.swift） |  |  |  | 済 | 済 | 済 |
| KnowledgeItemDetailView | シート（KnowledgeLedgerView.swift, KnowledgeOverviewView.swift） |  |  |  | 済 | 済 | 済 |
| KnowledgeLedgerView | シート（KnowledgeOverviewView.swift） |  |  |  | 済 | 済 | 済 |
| KnowledgeOverviewView | シート（SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| LegalDocumentView | フルスクリーン（AuthView.swift, ContentView.swift） |  |  |  | 済 | 済 | 済 |
| LicenseActivationView | シート（PaywallView.swift） |  |  |  | 済 | 済 | 済 |
| LifeLogCreationSheet | シート（LifeLogCreationSheet.swift） |  |  |  | 済 | 済 | 済 |
| LifeLogEditSheet | シート（LifeLogEntryDetailView.swift） |  |  |  | 済 | 済 | 済 |
| LifeLogEntryDetailView | シート（JournalArchiveView.swift, JournalMovementSheet.swift, PersonDetailView.swift） |  |  |  | 済 | 済 | 済 |
| LifeLogPhotoViewer | フルスクリーン（LifeLogEntryDetailView.swift） |  |  |  | 済 | 済 | 済 |
| MCPServerEditor | シート（MCPServersView.swift, MCPServiceSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| MailComposer | シート（MailDraftSheet.swift） |  |  |  | 済 | 済 | 済 |
| MailDraftSheet | シート（MailDraftsView.swift, NativeAIInterfaceView.swift, RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| MarketplaceDetailSheet | フルスクリーン（MarketplaceItemLink.swift, MarketplaceListRow.swift） |  |  |  | 済 | 済 | 済 |
| MeetingDetailView | シート（MeetingDetailView.swift） |  |  |  | 済 | 済 | 済 |
| MeetingHighlightsEditor | シート（MeetingDetailView.swift, SummaryExtractionView.swift） |  |  |  | 済 | 済 | 済 |
| MeetingInfographicGenerationSheet | シート（MeetingSummaryPosterEntry.swift） |  |  |  | 済 | 済 | 済 |
| MeetingSummaryPosterSheet | シート（MeetingSummaryPosterEntry.swift） |  |  |  | 済 | 済 | 済 |
| MoveFolderSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| OmiDeviceDetailView | フルスクリーン（ContentView.swift, ExternalRecorderSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| OmiPairingView | シート / フルスクリーン（ContentView.swift, OmiPairingReviewView.swift, RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| PDFSourcePartitionSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| PageHistorySheet | シート（DocumentDetailView.swift） |  |  |  | 済 | 済 | 済 |
| PageRevisionPreview | シート（PageHistorySheet.swift） |  |  |  | 済 | 済 | 済 |
| PaywallView | シート（ContentView.swift, ProfileEditorView.swift, WorkspaceSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| PeopleManagerSheet | シート（PeopleView.swift） |  |  |  | 済 | 済 | 済 |
| PersonEditSheet | シート（PeopleManagerSheet.swift, PersonDetailView.swift） |  |  |  | 済 | 済 | 済 |
| PhotoEditorView | シート（AIComposerBar.swift, LifeLogCreationSheet.swift, MeetingNotesContent.swift, PeopleManagerSheet.swift, ProfileEditorView.swift） |  |  |  | 済 | 済 | 済 |
| PresentationEditorView | シート（DocumentDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectChatRenameSheet | シート（ProjectChatView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectFilePickerSheet | シート（ProjectSourceAddSheet.swift, ProjectSourceIntakeSheet.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectNoteAttachSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectNoteEditSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectPhotoViewer | シート（ProjectChatView.swift, ProjectPhotoGrid.swift, SourceCitationList.swift） |  |  |  | 済 | 済 | 済 |
| ProjectSourceAddSheet | シート（ProjectSourceIntakeSheet.swift, RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectSourceIntakeSheet | シート（SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectSourceMembershipSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| ProjectSourcePrivacySheet | シート（ProjectSourceDetailView.swift, SourceSummaryOptionsSheet.swift） |  |  |  | 済 | 済 | 済 |
| RecentlyDeletedView | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| RecordAIEditSheet | シート（RecordAIEditComposer.swift） |  |  |  | 済 | 済 | 済 |
| RecordDiscardAlert | フルスクリーン（CaptureSessionView.swift） |  |  |  | 済 | 済 | 済 |
| RecordPrivacySettingsView | シート（LifeLogEntryDetailView.swift, MeetingDetailView.swift, PersonDetailView.swift, SummaryGenerationSheet.swift, TaskEditView.swift） |  |  |  | 済 | 済 | 済 |
| RecordingMethodSheet | シート（UpcomingEventsRow.swift） |  |  |  | 済 | 済 | 済 |
| RegisteredLLMEditor | シート（RegisteredLLMsView.swift） |  |  |  | 済 | 済 | 済 |
| RenameMeetingSheet | シート（HomeView.swift, MeetingDetailView.swift） |  |  |  | 済 | 済 | 済 |
| RenameSpaceSheet | シート（LibraryView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| SettingsView | シート（ContentView.swift） |  |  |  | 済 | 済 | 済 |
| SkillEditorView | シート（AIAnswerActions.swift, MarketplaceCreationMenu.swift, SkillDetailView.swift, SkillsView.swift） |  |  |  | 済 | 済 | 済 |
| SourceSummaryOptionsSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| SpeakerEditSheet | シート（MeetingTranscriptContent.swift） |  |  |  | 済 | 済 | 済 |
| SummaryExtractionView | シート（MeetingDetailView.swift） |  |  |  | 済 | 済 | 済 |
| SummaryFactEditor | シート（SummaryExtractionView.swift） |  |  |  | 済 | 済 | 済 |
| SummaryGenerationSheet | シート（JobsStatusView.swift, MeetingDetailView.swift） |  |  |  | 済 | 済 | 済 |
| SummaryTemplateEditor | シート（MarketplaceCreationMenu.swift, SummaryTemplateDetailView.swift, SummaryTemplateMarketplaceView.swift） |  |  |  | 済 | 済 | 済 |
| TaskDocumentPicker | シート（TaskEditView.swift） |  |  |  | 済 | 済 | 済 |
| TaskEditView | シート（AIMessageView.swift, MeetingTasksSection.swift, PersonDetailView.swift, ProjectChatView.swift, ProjectTasksView.swift, TaskEditView.swift, TasksView.swift） |  |  |  | 済 | 済 | 済 |
| TaskMeetingPicker | シート（TaskEditView.swift） |  |  |  | 済 | 済 | 済 |
| TeamCreateSheet | シート（RootTabView.swift, WorkspaceSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| TeamJoinSheet | シート（RootTabView.swift, WorkspaceSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| ToolbarIconButton | シート（BridgeSettingsView.swift, RootTabView.swift） |  |  |  | 済 | 済 | 済 |
| VideoTranscriptImportSheet | シート（ProjectSourceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| NoteShareSheet.swift（送る） | シート（MeetingDetailView.swift, HomeView.swift, LibraryView.swift, LibraryCollectionView.swift, SpaceDetailView.swift） |  |  |  | 済 | 済 | 済 |
| PersonTopicSheet.swift（人の話題） | シート（PersonDetailView.swift） |  |  |  | 済 | 済 | 済 |
| WebResearchSaveSheet | シート（AIMessageView.swift, WebResearchDetailView.swift） |  |  |  | 済 | 済 | 済 |
| WebhookEditor | シート（WebhookSettingsView.swift） |  |  |  | 済 | 済 | 済 |
| CompanyPresentationPreviewSheet.swift（追加ページ・会社書式） | シート（CompanyPresentationPreviewButton.swift） | 会社書式の追加ページ確認。標準書体とパレット | 段階E-3 | 済 | 済 | 済 |

## 対象外（DEBUG・検証用）

`*ExampleView`, `BrandLab*`, `StateGalleryView`, `MotionLoadingGalleryView`, `PerformanceLogView`, `*OperationCheckView`, `*EvidenceCheckView`, `DebugUIPreview` 配下の確認用画面。以下は利用者がReleaseで開けない、または開発用のため対象外として確認した。

| 済 | ファイル・画面名 | 分類と確認 |
|---|---|---|
| 済 | DesignSystemReviewView.swift（デザインと保存の検証／長文Markdown） | DEBUG専用の検証画面。標準書体・パレット・共通の空/ロード部品で確認 |
| 済 | IntelligenceMotionJSONView.swift（JSON） | DEBUG専用のモーション検証。文字は標準書体、JSONは等幅のまま |
| 済 | IntelligenceMotionLabInspector.swift（Motion Lab） | DEBUG専用の調整画面。本番導線へ出さない |
| 済 | PerformanceLogView.swift（計測と自己チェック） | DEBUG診断。標準書体・パレット・空状態を確認 |
| 済 | AudioDiagnosticsView.swift（音声処理の計測） | DEBUG診断。音声計測の数値と状態のみ、標準書体・パレット |
| 済 | SummaryDiagnosticsView.swift（要約の診断） | 失敗時のみ利用者が開く読み取り専用画面。上の全画面一覧へ追加 |
| 済 | DebugUIFixturePresenter.swift（DEBUG用の画面確認） | DEBUG専用の画面確認。要約の表紙・これまで・絵の確認用で、Releaseには出さない |
| 済 | NoteThreadView.swift（同じ会議のこれまで） | 記録から開く。話題ごとの今と前、ノートの一覧。標準書体・パレット・共通の行 |

## アプリ外の面（通知・アラート・トースト・拡張機能・コントロールセンター・AI生成画面）

| 済 | 面 | 確認内容 |
|---|---|---|
| 済 | 通知（ローカル通知・Live Activity通知） | 文面は既存の日本語のまま。ロック中に記録名を出さない設定を維持。通知UIはOSが描画 |
| 済 | アラート・確認ダイアログ | `MemoraPalette` の文字・危険色・面を使用。独自背景やぼかしを足さない |
| 済 | トースト（UndoToast等） | `MemoraPalette` と標準書体、44pt以上の操作、Reduce Motionで即時表示 |
| 済 | Share Extension（Share Extension/ShareCaptureView.swift、タイトル「Memoraに保存」） | 拡張機能の小さいスピナー `ShareSpinner` と標準書体、空/保存中/失敗の文言を維持 |
| 済 | コントロールセンター（MemoraRecordControl.swift） | ウィジェットと同じ `MemoraWidgetInk`／単色マイクアイコン。OSのガラス面に任せる |
| 済 | ウィジェット・ロック画面・Dynamic Island | 段階Dで `MemoraWidgetInk` とブランドマークへ統一。ウィジェット8面はライト/ダーク画像確認済み、ロック画面/Dynamic Island/時計は実機待ち（Device Pending） |
| 済 | 共有シート・書き出し（共有カード／要約ポスター／PDF／Web 2ページ） | ライト固定の紙色 `FFFDFA`・文字 `1C1A17`、`MemoraSignatureLine`、ロゴ。Webは標準フォントとライト/ダークのCSS変数 |
| 済 | AIが作る画面（`JSONRenderRuntime.html`） | 標準フォント系・パレット相当の色・面・アイコンを使い、外部フォントや旧アイコンを読み込まない |
