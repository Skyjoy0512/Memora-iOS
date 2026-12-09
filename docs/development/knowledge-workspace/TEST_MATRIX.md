# 検証マトリクス

| ゲート | Phase 1の検証 | 状態 |
| --- | --- | --- |
| 1. 設計 | ソースの可用性と生成状態を分離、既存ソース契約を保持 | 監査済み。差分レビュー待ち |
| 2. ビルド | 隔離候補と統合ビルド、Bitrig iOSプレビュー | B1隔離ビルドとBitrig iOSプレビュー成功 |
| 3. 機能 | 本番取り込みメソッドとモックで要約呼び出しゼロ。明示要約の既存テスト | SourceSummaryChecks通過。ReferenceSourceIntakeChecksは基準版で1回、統合版で0回 |
| 4. 回帰 | motion/loading、ソース準備・ストレージ・Web復旧・取り込み・要約 | motion/loading、Storage、Preparation、SourceSummary、WebSourceChecks、WebRecovery、BackupRestore通過 |
| 5. データ | 旧要約、再起動後の可用性、復元 | 未検証 |
| 6. プライバシー | 取得と送信を分離。外部AI拒否、明示生成、アクセス制限、引用 | E1 AttachmentScopeChecks通過。全文の確認は未完了 |
| 7. UI | 保存後に元の画面へ戻る、行状態、詳細・原文・引用、VoiceOver・ダークモード | URL保存後にライブラリへ戻りWeb行が表示。詳細は部分取得・原文の初期非表示と開いた後の本文・元のページ・要約と更新の別メニューを確認 |
| 8. 性能・コスト | 自動LLM回数、起動、検索、背景からの再開 | 未検証 |

後続は所属解除・削除・重複、プロジェクト分離、PagesのIMEと再起動、素材別のLibraryプレビューを追加する。ホスト、シミュレーター、実機の結果には確認した範囲を併記する。

## 後続フェーズの確認

- D1 iOSでWorkspace作成後、チャット／成果物／ソースを切り替え、3タブで共通入力を確認。写真、関連タスク、共有の実地確認は未実施。
- E2 ProjectWorkspaceV2Checksで旧ソースの読み取り、複数参照のJSON往復、解除後の別参照と原本ID、古い証拠の不一致を確認。リンクと権限の統合テストはC2/E3後。
- G1 iOSで空白ページ作成、即時編集、題名・本文の保存と一覧反映を確認。新規編集ツール、IME変換中の操作、再起動後の復元は未検証。

- 再開後にD2とB3のiOSプレビューを実施。ピン留め、アーカイブ、解除と、URLを個人Workspaceへ保存して自動で詳細に遷移しないことを確認。
- G2は日本語キーボードの未確定状態、かなから漢字への変換、変換確定後の保存と再表示を確認。自動コミット・Undo・AI編集は未検証。
- H3は実SQLiteで参照追加・解除、重複、再起動、書き込み失敗、共有・保護時の拒否を検証。H2の対象E2Eは3タブとノートの2件が通過。
- E3の検索品質は合成素材のFTSで hit@1 23/23、根拠なし5/5、p95 4.06 ms。LLM回答品質や本番ワークスペースの速度は未測定。
- iOSはLibraryのページとWebフィルター、ソース詳細の参照追加・解除を確認。実PDF/PDFKit/Vision OCR、ページ引用、抽出再開はmacOSホストで確認。
- C3/D3はiOSでサイドメニューからWorkspace一覧を開き、追加シートから既存Webソースを選択。既存のリンク済み資料を候補から除外し、追加後にソース件数が1件から2件に増えることを確認。
- F2はiOSでリストからグリッドへ切り替え、Webのドメインとページ本文の表示、フィルター、Libraryからのページ作成・本文保存、再起動後のグリッド復元を確認。グリッドの複数選択や多数データの描画性能は未検証。
- E5は隔離・統合ビルド、Web復旧のホストテストと合成FTS検索テストが成功。プロバイダーへ渡される注記とAI回答での反映は未検証。
- G3はiOSで、ページ本文をシートで入力して保存ボタンを押さずに待つと自動保存され、ツールバーが完了に変わることを確認。完了からライブラリへ戻り、開き直しても本文が残った。インライン編集中に同じページをシートで保存しても、戻る・開き直しで古い本文へ戻らないことを確認。ドラフトキーはSQLiteの保存後に残っていない。
- F3は隔離・統合のiOSビルドが通過。同時実行・待機上限、キャンセル時の待機解除、保護・復元・シーン・Workspace世代の直前確認、Workspace単位のキャッシュをコードレビューで確認した。検証用にローカルPDFソース（KWGridPreview.pdf）を追加し、Libraryグリッドで先頭ページのプレビューが60×80で表示されることを確認。通常のファイル取り込み経由ではないfixture。
- D4はiOSでKWPreview1205のチャットタブを使い、名前変更、長押しメニューからの確認付き削除、チャット名での絞り込み、該当なしの案内、チャット詳細へ移動した際の検索解除と共通入力欄の復帰を確認。検索中に新規作成の空状態が出ないことを確認。
- 統合後の回帰: SourceIntake、ProjectSourceStorage、ProjectSourcePreparation、SourceSummary、BackupRestore、WebRecovery、AttachmentCitation、ProjectCitationLocation、MotionLoading、ProjectChatExecution/Dispatch、ConversationEvidence、AgentOutcome、AskAIIntegrationScenario、ProjectSearchQuality、EditorDraft、Artifact/CompanyPresentation、DocumentPDFが通過。実機・実LLM・実ネットワークは未検証。
- Pagesの既存下書き形式と日本語復元のホストテスト、Office成果物のホスト検証が通過。G3の自動保存はiOSで確認済み。Officeアプリ側の描画は別途検証する。
- iOS 27.2でOffice E2Eが通過。診断一覧のスクロールを補い、既存の開発用入口でWord・Excel・PowerPointの保存後に原文の再読込・検索・引用・SQLiteからの再読込を確認した。手動システムファイル選択とOffice本体での表示は別項目。
- KW-P1は統合iOSビルドが成功。URL単独段落の判定、同時取得2件、メモリキャッシュ100件、表示消滅時のキャンセル、URL以外の段落を変えないことをコードレビューで確認。専用iOS 27.2シミュレーターのE2E（`tests/knowledge-page-url-card.e2e.ts`）で、URLだけのページが保存操作なしで保存され、開き直しでexample.orgの取得済みカード（ドメイン・タイトル・説明）を表示することを確認。Dynamic Type・ダークモード・取得失敗時の簡易行は未検証。
- 専用iOS 27.2シミュレーターで、URLだけのページの自動保存→開き直し→リンクカード、Workspaceの3タブ、ノートの保存・抽出・再起動後の再表示のE2Eが通過。
- 専用iOS 27.2シミュレーターのE2E（`tests/knowledge-workspace-ai-import.e2e.ts`）で、AI履歴を1件シードし、Workspaceのその他→Ask AIの履歴から追加→新しいチャットに質問・回答・エンジン表示が保存されることを確認。
- 追加回帰: ReferenceSourceIntake（全対象経路で要約呼び出しゼロ）、InlineCitation、AnswerPresentation、ComposerLayout、InlineLinks（stubを現行の `contextCharacterLimit(for:llm:task:)` に更新して通過）、MarkdownUpdateBenchmark（ホストCPU計測）。
- 専用iOS 27.2シミュレーターのE2E（`tests/knowledge-page-workspace-move.e2e.ts`）で、ワークスペースAのページを詳細からBへ移動し、Bの成果物に表示されAから消えることを確認。未分類への移動と共有・保護時の拒否は未検証。
- 専用iOS 27.2シミュレーターのE2E（`tests/knowledge-page-history.e2e.ts`）で、ページを2回編集して閉じ、変更履歴から最初の版を開いて復元し、詳細にその本文が戻ることを確認。履歴の上限20件・共有/保護時の拒否・復元競合は未検証。
- ページ変更履歴の追加後、Artifact/CompanyPresentation、InlineCitation、BackupRestore、AskAIIntegrationScenario、Slide、DocumentPDFのホスト検証が通過。MemoraDocumentを直接コンパイルする検査へ `DocumentPageRevision.swift` を追加した。

## 構造改修（2026-12-09）

| ゲート | 確認内容 | 状態 |
| --- | --- | --- |
| ビルド | `bitrig build -destination generic/platform=iOS Simulator` | 成功（警告は既存の非推奨APIのみ） |
| ホスト回帰 | ProjectSourceStorage、ReferenceSourceIntake、ProjectSourceImport、ProjectSourcePreparation、ProjectSourceWebRecovery、BackupRestore、ComposerLayout、Motion/Loading、Optimization、Ask AI統合 | すべて成功 |
| 3タブ | `root-tab-navigation.e2e.ts` 10件 | 成功 |
| ライブラリ／プロジェクト | `knowledge-library-visibility.e2e.ts` 2件（専用ソースの非表示・検索・削除復帰、ライブラリ由来ページの表示維持） | 成功 |
| プロジェクト画面 | `workspace-journal.e2e.ts` 5件（3タブ、ダーク、ソース統合、一覧フィルター、取り込み入口） | 成功 |
| ジャーナル保管 | `journal-failure.e2e.ts` 2件（既存記録の読込・編集・再起動、作成入口なし） | 成功（初回起動だけ再実行で通過） |
| ページ移動 | `knowledge-page-workspace-move.e2e.ts` | 成功 |
| ページ履歴／URLカード | `knowledge-page-history.e2e.ts`、`knowledge-page-url-card.e2e.ts` | 成功 |
| プロジェクトAI | `source-ask-ai.e2e.ts`（オンデバイス、引用、再起動） | 成功 |
| AI履歴取り込み | `knowledge-workspace-ai-import.e2e.ts` | 成功 |
| 画面回帰 | `experience-polish.e2e.ts` 9件、`memora.e2e.ts` 14件、`design-refresh.e2e.ts` 6件、`workflow-polish.e2e.ts` 3件、`collection-polish.e2e.ts` 4件、`screen-review-samples.e2e.ts`、`native-header.e2e.ts`、`screen-polish.e2e.ts`、`uiux-review.e2e.ts` | 成功 |
| スクリーンショット | ライブラリ、プロジェクト一覧、プロジェクトのチャット／ソース、設定のジャーナル保管 | `reports/screenshots/` |
| 所属変更の確認 | 録音・ページが別プロジェクトにある場合の確認ダイアログ | 実装済み。E2Eは未実施（コードレビューで確認） |
| 未検証 | 実機、VoiceOver、Dynamic Type、Reduce Motion、実LLM/実ネットワーク、多数データ性能 | 未実施（成功扱いにしない） |

## ブランド復元（2026-12-09）

- `main` のブランド統合を `feat/knowledge-workspace` へマージ。
- プロジェクト一覧の `MemoraProjectCover`、Paper パレット、Assembly / Retrieval、ウィジェットのマークを復元。
- `run-design-refresh-checks.sh` 通過。
- `root-tab-navigation.e2e.ts` 10件通過。
- simulator でプロジェクト一覧のブランドカバー（MemoraArtwork02）表示を確認。
