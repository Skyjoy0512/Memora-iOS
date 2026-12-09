# Memora — IA Redesign Rollback

更新: 2026-12-09

## 1. コードのロールバック

基準点:

- タグ: `pre-ia-redesign-2026-12-09`
- コミット: `7958aff19ade2d0a5380807253dd2f326877f445`
- 分岐元: `feat/knowledge-workspace`

手順:

```sh
git switch feat/ia-redesign
git log --oneline            # 戻したい機能コミットを確認
git revert <sha>             # 公開済みの履歴は書き換えない
```

作業全体を捨てる場合（ローカルのみ）:

```sh
git switch feat/knowledge-workspace
git branch -D feat/ia-redesign
```

`origin` へ push 済みのブランチは force-push しない。`git revert` を使う。

## 2. データのロールバック

この改修で追加する保存値は **すべて任意項目**:

| 保存先 | 追加項目 | 旧ビルドでの扱い |
| --- | --- | --- |
| `MemoraSpace` JSON | `parentFolderID`, `sortOrder`, `isFavorite`, `includesSubfoldersInAI` | 無視。全フォルダがフラットに見える |
| `Meeting` | `additionalSpaceIDs` | 無視。主所属 (`spaceID`) のみ見える |
| `MemoraDocument` | `additionalSpaceIDs` | 無視。主所属のみ見える |
| 自動分類ルール | 新規キー `memoraAutoFilingRules.v1`。バックアップの `autoFilingRules`（任意）にも含む | 未知キーとして無視。旧ビルドで復元するとルールだけ失われる |

旧ビルドへ戻すと、追加フォルダ参照と自動分類ルールは **表示されない** が、
元のファイル・議事録・主所属は失われない。

### 戻す前の必須手順

1. Settings › データ管理 › バックアップから書き出す。
2. 書き出したファイルが読めることを確認する。
3. アプリを終了してから旧ビルドをインストールする。

### 復元

Settings › データ管理 › バックアップから復元する。復元は既存の検証を通り、
失敗時は現在のストアを置き換えない。

## 3. 途中終了時の再開

- データ移行は起動時の一括変換を行わない。既存レコードを書き換えず、
  新しい項目を読むだけなので、途中終了でも半端な状態にならない。
- 自動分類ルールの保存に失敗した場合、モデルは以前の値を保持し、
  `persistenceFailureMessage` に理由を出す。
- 作業を再開するときは `IA_REDESIGN_PROGRESS.md` の状態表と
  `IA_REDESIGN_VALIDATION.md` の最終ビルド結果から始める。
