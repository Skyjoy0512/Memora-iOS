# Memora — IA Redesign Progress

更新: 2026-12-09
ブランチ: `feat/ia-redesign`

状態の凡例: `完了` / `実装中` / `未着手` / `保留（理由）`

## Phase 0 — Audit & Safety

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| 作業ツリー確認 | 完了 | 未コミット変更なし |
| 基準コミット記録 | 完了 | `7958aff1` |
| タグ | 完了 | `pre-ia-redesign-2026-12-09` |
| 作業ブランチ | 完了 | `feat/ia-redesign` |
| 管理ファイル | 完了 | PLAN / PROGRESS / VALIDATION / ROLLBACK |
| ベースラインビルド | 完了 | `bitrig build` 成功（VALIDATION 参照） |

## Phase 1 — Information Architecture

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| 3 タブ再編 | 実装中 | ホーム / ライブラリ / Ask AI |
| homePath | 実装中 | 独立スタック |
| Home 画面 | 実装中 | 次の会議 + 議事録 |
| 共通行 | 実装中 | LibraryEntryRow |
| ジャーナル除外維持 | 完了 | 既存どおり保管画面のみ |

## Phase 2 — Library & Folder System

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| フォルダ階層モデル | 実装中 | 任意項目で後方互換 |
| フォルダ操作 | 実装中 | 作成・名称変更・移動・お気に入り・削除 |
| ライブラリルート | 実装中 | フォルダ / 未分類 / すべて / お気に入り |
| フォルダ詳細 | 実装中 | ファイル / チャット / 成果物 |
| 複数フォルダ所属 | 実装中 | additionalSpaceIDs / additionalProjectIDs |
| 既存ファイル追加 | 実装中 | 全種別 |
| 削除の安全側 | 実装中 | 中身は親または未分類へ |

## Phase 3 — Workspace Integration

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| 子孫フォルダの AI 参照 | 実装中 | コンテキストに子孫を含める |
| 成果物の Library 導線 | 完了 | 既存 DocumentRow / 詳細を再利用 |

## Phase 4 — Meeting Automation

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| ルールモデル | 実装中 | EventKit 外部識別子 |
| 初回提案 UI | 実装中 | 今回のみ / 自動追加する |
| 保存先解決 | 実装中 | カレンダー開始時 |
| ルール管理 | 実装中 | フォルダ設定 |

## Phase 5 — Search & Import

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| 横断検索 | 実装中 | 既存インデックスを再利用 |
| フィルター | 実装中 | 種類・所属・期間 |
| 取り込み整理 | 実装中 | Home/Library/Folder |

## Phase 6 — Quality & Regression

| 項目 | 状態 | 備考 |
| --- | --- | --- |
| ビルド | 未着手 | |
| SelfChecks | 未着手 | RootTab 期待値の更新が必要 |
| E2E | 未着手 | 実行可能範囲を VALIDATION に記録 |
| アクセシビリティ | 未着手 | |
| バックアップ往復 | 未着手 | |

## 作業ログ

- 2026-12-09: Phase 0 完了。既存 IA の監査、タグ・ブランチ作成、ベースライン
  ビルド確認、管理ファイル作成。
