# Bitrig と GitHub の同期

## リモート

| 名前 | URL | 用途 |
| --- | --- | --- |
| `origin` | `https://api.bitrig.app/repo/a8e58691-1b31-4bb3-8c2f-f9dec163a2ea` | Bitrig の作業リポジトリ |
| `github` | `https://github.com/Skyjoy0512/Memora-iOS.git` | 外部レビュー用 |

`origin` は変更・削除しない。GitHub は別リモートとして追加し、`main` だけを同期する。
通常開発は `main` のみで行い、新規ブランチや作業用 worktree を作成しない。
既存の `main` 以外のブランチは調査・削除候補の報告対象であり、触らない。

## 同期

```bash
tools/sync-remotes.sh
```

スクリプトは次を行う。

1. 作業ツリーに未コミット変更があれば警告する（同期自体はコミット済みの `main` のみ）。
2. `origin` と `github` を fetch する。
3. 両リモートの `main` がローカル `main` の祖先であることを確認する。
   リモートに独自コミットがあれば、上書きせず停止する。
4. `origin main:main`、`github main:main` の順に push する。強制 push はしない。
5. 両リモートの `refs/heads/main` がローカル SHA と一致することを確認する。

リモートに独自コミットがある場合は、fetch して内容を確認し、ローカルへ merge してから
もう一度実行する。履歴の書き換え、`--force`、`--force-with-lease` は使わない。

## 公開前の確認

公開リポジトリへ push する前に、少なくとも次を確認する。

```bash
git diff --check
git grep -n -I -E 'sk-proj-|sk-ant-|AIza[0-9A-Za-z_-]{35}|gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----|xox[baprs]-[A-Za-z0-9-]{10,}|sk_live_[0-9A-Za-z]{10,}'
git ls-files | rg -i '\.(p8|p12|pem|key|cer|mobileprovision|mobileconfig|env|keystore|jks|pcap)$'
```

- APIキー、OAuthトークン、秘密鍵、署名証明書、`.env` はコミットしない。
- テスト用のメールアドレスは `example.invalid` などを使う。
- `Project.json` の `MemoraFirebaseAPIKey`、`MemoraGoogleClientID`、
  `MemoraIntelligenceURL`、`MemoraMarketplaceURL` は空のままにする。
- ライセンス本文や上流パッケージのメタデータに含まれる公開連絡先は秘密情報ではない。

## 現在の状態

- 2026-11-30: `main` を `acf8bc2f` で `origin` と `github` の両方へ fast-forward 同期。
- GitHub の `main` にローカルへないコミットはなかった。
- 公開差分の追加行に APIキー、秘密鍵、認証情報、個人の連絡先は見つからなかった。
