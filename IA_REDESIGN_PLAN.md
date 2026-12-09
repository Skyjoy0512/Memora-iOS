# Memora — Information Architecture Redesign Plan

更新: 2026-12-09
対象ブランチ: `feat/ia-redesign`（`feat/knowledge-workspace` から分岐）
基準コミット: `7958aff1`（タグ `pre-ia-redesign-2026-12-09`）

## 0. 前提と進め方

- 実装・検証は OpenCode / DeepSeek V4.1 Flash 1017 のみで行う。
- 各 Phase は小さなコミットに分ける。ビルド不能な状態でコミットしない。
- 未実装・未検証の項目を完了として扱わない。`IA_REDESIGN_VALIDATION.md` に
  実行したコマンドと結果だけを書く。
- 既存の SQLite ストア、音声ファイル、バックアップ形式を壊さない。
  新しい保存値はすべて任意項目とし、旧ビルドでも読める形にする。

## 1. 改修前の情報アーキテクチャ（監査結果）

| 領域 | 現行 |
| --- | --- |
| ルートタブ | ライブラリ (`files`) / プロジェクト (`projects`) / Ask AI |
| ライブラリ | 取得日順のファイル一覧。Meeting・ProjectSource・MemoraDocument を別セクションで表示 |
| プロジェクト | `MemoraSpace` のフラット一覧。詳細は チャット / 成果物 / ソース |
| 所属 | `Meeting.spaceID`、`MemoraDocument.spaceID` の単一所属。`ProjectSource.projectID` + `additionalProjectIDs` は複数参照可 |
| ジャーナル | メインタブから外済み。`JournalArchiveView` で保管 |
| 取り込み | ライブラリとプロジェクトで別メニュー。どちらも `CaptureMenuSheet` / `ProjectSourceAddSheet` |
| 検索 | ライブラリは Meeting 全文・ProjectSource 本文・Document を同じ画面で検索するが、セクションが分かれる。プロジェクトはタブ単位 |
| カレンダー | `CalendarService.upcoming` → `UpcomingEventsRow` → 録音。`Meeting.calendarEventID` を保存 |
| 自動分類 | なし（同名タイトルの推定のみ `recurringProjectID` 相当が要約側にある） |

### 主要ファイル（実測）

- `App/RootTab.swift`, `App/RootTabView.swift`, `App/RootTabBar.swift`, `App/RootNavigation.swift`
- `App/LibraryView.swift`（1203 行）, `App/LibraryRecordRow.swift`, `App/LibraryKnowledgeCard.swift`
- `App/ProjectsRootView.swift`, `App/ProjectsView.swift`, `App/SpaceDetailView.swift`（463 行）
- `App/MemoraModel+Spaces.swift`, `App/MemoraModel+Navigation.swift`, `App/MemoraModel.swift`
- `App/Meeting.swift`, `App/ProjectSource.swift`, `App/MemoraDocument.swift`, `App/MemoraSpace.swift`
- `App/ProjectFilePickerSheet.swift`, `App/ProjectSourceMembershipSheet.swift`, `App/BulkSpacePickerSheet.swift`
- `App/UpcomingMeetingStore.swift`, `App/CalendarService.swift`, `App/MeetingSummarizer.swift`
- `App/MemoraModel+ProjectChat*.swift`, `App/ProjectContextBuilder.swift`, `App/ProjectSearchIndex.swift`

## 2. 目標とする情報アーキテクチャ

```
ホーム ─ 今日/次の会議・最近の議事録・過去の議事録
ライブラリ ─ フォルダ階層 + 未分類 + すべてのファイル + お気に入り + 横断検索
Ask AI ─ 既存の会話・RAG・資料作成
```

- 議事録 (`Meeting`) が主要な成果物。録音・文字起こし・要約は 1 つの
  ドキュメントのライフサイクルとして同じ行から開く。
- フォルダ (`MemoraSpace` を拡張) は階層を持つ。プロジェクトという別概念を
  UI からなくし、フォルダ詳細の ファイル / チャット / 成果物 で AI ワークスペース
  としても使える。
- フォルダは最大 5 階層。循環移動を禁止。削除時は中身を消さず、親フォルダまたは
  未分類へ戻す。
- 1 つのファイルは複数フォルダから参照できる。実体は 1 つ。
  実装は `Meeting` / `MemoraDocument` に `additionalSpaceIDs` を追加し、
  `ProjectSource.additionalProjectIDs` と同じ「参照」方式にする。

## 3. 実装フェーズ

### Phase 0 — Audit & Safety（完了条件: 記録とタグ）

- [x] 基準 SHA・作業ツリー確認
- [x] タグ `pre-ia-redesign-2026-12-09`
- [x] 専用ブランチ `feat/ia-redesign`
- [x] 管理ファイル 4 点
- [x] ベースラインのビルド確認（`IA_REDESIGN_VALIDATION.md`）

### Phase 1 — Information Architecture

- [ ] `RootTab` を ホーム / ライブラリ / Ask AI に再編（旧 raw value を解決）
- [ ] `RootNavigation` に `homePath` を追加し、タブごとの独立スタックを維持
- [ ] `HomeView`: 次の会議・録音中・最近の議事録・過去の議事録（今日/昨日/今週/それ以前）
- [ ] 議事録中心の共通行 `LibraryEntryRow`
- [ ] 旧ジャーナルはメインタブに出さず、Settings の保管画面と既存データを維持

### Phase 2 — Library & Folder System

- [ ] `MemoraSpace` に `parentFolderID`, `sortOrder`, `isFavorite` を追加（任意）
- [ ] フォルダ作成・サブフォルダ作成・名前変更・移動・お気に入り・削除
- [ ] 5 階層制限と循環防止をストレージ層で検証
- [ ] ライブラリルート: フォルダ / 未分類 / すべてのファイル / お気に入り / チーム共有
- [ ] フォルダ詳細: ファイル（サブフォルダ含む）/ チャット / 成果物。初期タブはファイル
- [ ] 共通ファイル一覧（議事録・ノート・PDF・Office・Web・YouTube・写真・成果物）
- [ ] 既存ファイルの追加（`ProjectFilePickerSheet` を全種別に拡張）
- [ ] 複数フォルダ所属と「取り除く」（実体を消さない）
- [ ] フォルダ削除時の影響範囲表示と安全な退避

### Phase 3 — Workspace Integration

- [ ] フォルダ詳細の AI 参照範囲（自身 + 子孫）を表示
- [ ] プロジェクトチャットの根拠に子孫フォルダを含める
- [ ] 成果物は既存の資料生成をそのまま利用し、Library からも開ける

### Phase 4 — Meeting Automation

- [ ] `MeetingAutoFilingRule`（EventKit の外部識別子 + カレンダー ID）
- [ ] 初回保存時の「次回以降も追加しますか？」（今回のみ / 自動追加する）
- [ ] カレンダー予定から開始した録音の自動保存先解決
- [ ] フォルダ設定からルールの確認・一時停止・解除
- [ ] 同名でもシリーズ識別子が異なる会議を混同しない

### Phase 5 — Search & Import

- [ ] ライブラリ横断検索（フォルダ名・議事録・本文・文字起こし・ノート・Web・PDF・YouTube・写真OCR・成果物・人物）
- [ ] 種類 / 所属 / 期間フィルター
- [ ] 取り込みメニューを Home / Library / Folder で整理
- [ ] リンク取り込み後に詳細へ飛ばない（既存挙動を維持）

### Phase 6 — Quality & Regression

- [ ] iOS Simulator ビルド
- [ ] SelfChecks（アプリ内）の更新と確認
- [ ] E2E（既存基盤で実行できる範囲）
- [ ] ダークモード / Dynamic Type / Reduce Motion / VoiceOver の確認
- [ ] バックアップ書き出し・復元の往復確認

## 4. 設計判断

1. **タブ raw value**: `home` を新設し、`library` は旧 `files` と `projects` の
   両方から解決する。旧 `home`/`journal`/`tasks` は新しい `home` へ解決する。
   保存済みの選択が別画面を開かないようにする。
2. **フォルダ = 既存 `MemoraSpace`**: データモデルを置き換えず、階層項目を追加する。
   チャット・共有・成果物・バックアップは既存の経路をそのまま使う。
3. **複数所属**: 原本は 1 つ。`spaceID` を主所属、`additionalSpaceIDs` を参照として
   持つ。フォルダから取り除く操作は参照だけを消す。
4. **議事録行**: アイコンは文書、タイトル、日時・長さ・所属。要約プレビューは
   Home では出さない。処理中・失敗だけ状態を出す。
5. **自動分類**: EventKit の `calendarItemExternalIdentifier` を第一キーにする。
   取得できない場合はカレンダー ID + 定期イベントのタイトルで候補を作るが、
   同名だけでは自動適用しない。手動指定があれば常に優先する。
6. **検索**: 既存の `CollectionSearch`、`ProjectSearchIndex`、写真 OCR インデックス、
   `meetingSearchTexts` を再利用し、新しい全文インデックスを重複して作らない。

## 5. 非目標

- 録音・文字起こし・要約エンジンの置き換え。
- クラウド同期・チーム権限モデルの変更。
- 未実装サービス（Memora Intelligence サーバー等）を実装済みに見せること。
- ジャーナル保存データの削除。
