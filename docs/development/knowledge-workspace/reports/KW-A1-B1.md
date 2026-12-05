# ソース準備と要約の分離

- Task ID — KW-A1 / KW-B1
- Status — 調査とB1実装完了。Phase 1全体の判定は未確定
- Summary — 監査の初回は時間切れ。対象を限定した再調査で、Web・YouTube・ローカル準備、提供字幕、メモ保存、Web再取得の要約呼び出しを特定。B1は最初の3ファイルで自動要約を除去。再取得はC1が担当。
- Changed Files — `MemoraModel+ProjectSources.swift`、`MemoraModel+SourceTranscript.swift`、`ProjectSourceAddSheet.swift`
- Tests — 隔離iOS Simulatorビルド、既存motion/loading、ProjectSourceStorageChecks、ProjectSourcePreparationChecks、SourceSummaryChecks通過。新しいLLM回数テストと統合UI検証は進行中。
- Risks — 実機、全Shareルートとネットワーク実地検証、Web再取得は未確認。
- Next Action — C1とH1を統合し、Web取得・抽出品質を検証。
- Report Path — 本ファイル。OpenCode `knowledge-audit-moi6yxas/phase1-narrow`、監督候補 `run-pa1w4h3w`。
