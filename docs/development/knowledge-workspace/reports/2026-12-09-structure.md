# 構造改修レポート（2026-12-09）

## 変更の要点

- メインタブ: ライブラリ / プロジェクト / Ask AI。
- ライブラリ: 内部セグメントを廃止し、取得した情報の時系列一覧に限定。
- プロジェクト: 独立したタブ・スタック・検索。詳細は チャット / 成果物 / ソース。
- ジャーナル: メイン UI から除外。Settings › ジャーナル（保管）で保存済み記録を読む。
- 表示と権限の分離: `LibraryVisibility` を追加し、通常一覧の表示だけを制御。
- 取り込み: プロジェクトの「ソースを追加」に統合。登録後の自動遷移を停止。

## ブランド復元

作業ブランチが `main` のブランド統合より前から分岐していたため、`main` をマージした。
Paper パレット、コンパクトプロジェクトカバー、Assembly / Retrieval モーション、
ウィジェットのマークを復元し、プロジェクト一覧を `MemoraProjectCover` に接続した。
ブランドラボのアイコン指定も `Image(icon:size:)` に修正した。

## データ

- `Meeting.libraryVisibility`、`MemoraDocument.libraryVisibility`、`ProjectSource.libraryVisibility` は任意項目。
- 値なし = 表示（旧データを推測で隠さない）。
- プロジェクト内で取得 = `.projectOnly`。ライブラリで取得 = `.visible`。
- プロジェクト削除、最後の所属解除、未分類への移動で `.projectOnly` は `.visible` に戻る。
- ID、抽出本文、引用、要約、添付、チャット、バックアップ形式は維持。

## 検証

```text
bitrig build -destination 'generic/platform=iOS Simulator'       成功
bash tools/checks/run-project-source-storage-checks.sh          成功
bash tools/checks/run-reference-source-intake-checks.sh         成功
... ProjectSourceImport / Preparation / WebRecovery / BackupRestore / ComposerLayout /
    MotionLoading / Optimization / Ask AI統合 / SourceIntake / VideoTranscript 成功
e2e run tests/root-tab-navigation.e2e.ts                        10/10
e2e run tests/knowledge-library-visibility.e2e.ts               2/2
e2e run tests/workspace-journal.e2e.ts                          5/5
e2e run tests/journal-failure.e2e.ts                            2/2
e2e run tests/source-ask-ai.e2e.ts                              1/1
e2e run tests/knowledge-page-workspace-move.e2e.ts              1/1
e2e run tests/knowledge-page-history.e2e.ts + url-card           2/2
e2e run tests/knowledge-workspace-ai-import.e2e.ts               1/1
e2e run tests/experience-polish.e2e.ts                           9/9
e2e run tests/memora.e2e.ts                                     14/14
e2e run tests/design-refresh.e2e.ts                              6/6
e2e run tests/workflow-polish.e2e.ts                             3/3
e2e run tests/collection-polish.e2e.ts                           4/4
e2e run tests/screen-review-samples.e2e.ts                       1/1
e2e run tests/native-header.e2e.ts + screen-polish                 12/12
e2e run tests/uiux-review.e2e.ts                                 3/3
```

スクリーンショット: `reports/screenshots/`（ライブラリ、プロジェクト一覧、プロジェクトのチャット、ソース、設定のジャーナル保管、保管画面）。

## 未検証（成功扱いにしない）

- 実機、VoiceOver、Dynamic Type、Reduce Motion、Reduce Transparency。
- 実 LLM / 実ネットワーク、課金・外部連携。
- プロジェクト変更確認の E2E（録音・ページの所属変更ダイアログは実装済み）、大量データの描画性能、Share Extension からの全経路。
- 旧ビルドへ戻した場合の `projectOnly` 区別の消失（表示のみの情報のため、データ本体は残る）。

## ロールバック

1. コード: この改修の直前コミット（バックアップブランチ `backup/knowledge-workspace-pre-restructure`）へ戻す。
2. データ: 変更前に Settings › データ管理 › バックアップで書き出したパッケージを復元する。
3. 追加の任意項目は旧ビルドでも無視される。旧ビルドで保存したデータは、再度このビルドで読み込める。
