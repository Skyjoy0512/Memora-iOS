# Memora — IA Redesign Validation

更新: 2026-12-09
ブランチ: `feat/ia-redesign`

このファイルには **実際に実行したコマンドと結果** だけを書く。
未実行のテストを成功として記載しない。

## 環境

- Xcode / iOS 27.2 SDK
- Bitrig 組み込みビルド（`bitrig build` / `bitrig preview` / `bitrig test`）
- Simulator: `generic/platform=iOS Simulator`

## Phase 0

### ベースライン

```
$ git rev-parse HEAD
7958aff19ade2d0a5380807253dd2f326877f445
$ git status --porcelain
（出力なし）
$ bitrig build -destination 'generic/platform=iOS Simulator'
（結果は下の「ビルド履歴」に追記）
```

## ビルド履歴

| 日時 | コマンド | 結果 | ログ |
| --- | --- | --- | --- |
| 2026-12-09 | `bitrig build -destination 'generic/platform=iOS Simulator'`（基準コミット） | 成功 | `/tmp/ia-baseline-build.json` |

## SelfChecks

未実行。`App/SelfChecks.swift` の Main navigation / Destination icons は
タブ再編後に期待値を更新してから実行する。

## E2E

未実行。既存の E2E は `tests/*.e2e.ts` にあり、`e2e.config.ts` の設定に従う。
実行したシナリオだけをここへ追記する。

## 手動確認（Simulator）

未実施。実装完了後にスクリーンショットを取得し、ライト / ダーク、
Dynamic Type、Reduce Motion の順で確認する。

## 既知の未検証項目

- 実機の Bluetooth レコーダー連携
- 実カレンダーでの定期イベント識別（EventKit の外部識別子の実データ確認）
- チーム共有の受信側表示
