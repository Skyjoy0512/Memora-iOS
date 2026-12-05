# 現在の進捗

- 基準は Bitrig `3ab72c86`、調査時のGitHub mainは `f8362113`。改修ブランチは `feat/knowledge-workspace`。
- OpenCode 2.4.2 のモデル一覧と実応答で `opencode-go/deepseek-v4.1-flash` を確認。サーバー側チェックポイントは独立検証の対象外。外部Codex CLIの既定モデルへの切替を避けるため、レビューは現セッション内で行う。
- 知識/Workspace、ライブラリ/Pagesの監査を並列実行。既存の永続化・索引・編集基盤を再利用する。
- KW-B1、KW-C1、KW-H1は別々の隔離コピーで実装中。現時点で完了したアプリ変更や実機テストはない。
