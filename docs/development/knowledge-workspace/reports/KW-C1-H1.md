# 取得状態の表示と要約回数検証

- Task ID — KW-C1 / KW-H1
- Status — 統合済み
- Summary — 取得状態を行で表示。原文・保存済み要約を明示操作で開く。元ページとプレビューを保持し、Web再取得から自動要約を外した。既存の本文読み込みと引用スクロールを維持。
- Changed Files — `ProjectSourceDetailView.swift`、`ProjectSourceRow.swift`、`ReferenceSourceIntakeChecks.swift` とランナー
- Tests — 両候補の回帰・隔離ビルド成功。要約呼び出しのホストテストは、基準版で1回で失敗し統合版では全ケース0回。iOSで公開URL登録、詳細へ自動遷移しないこと、初期非表示、開いた原文、元ページと部分取得表示を確認。
- Risks — 引用からの直接ジャンプ、実機、アクセシビリティ全条件、再取得の実行は未検証。参照追加は別タスク。
- Next Action — Web品質とメタデータのみの表示、実運用の引用・再起動・Shareを検証。
- Report Path — 本ファイル。監督候補 `run-519s44ug`、`run-l8ittpwc`。
