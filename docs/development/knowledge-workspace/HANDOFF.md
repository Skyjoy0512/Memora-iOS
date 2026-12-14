# 再開位置

- 現在の開発ブランチは `main` のみ（過去の `feat/knowledge-workspace` は履歴として統合済み）。先に [進捗](PROGRESS.md) と [タスク](TASKS.md) を読む。再開前にローカルHEADとBitrig同期状態を照合する。新規ブランチは作成しない。
- [監督ランナー](../../CODEX_OPENCODE_WORKFLOW.md) の実行はWorkspaceSSDの `Development/Agents/MemoraSupervisor`。B1、C1、B2、D1、D2、D3、G1、G2、E1、E2、E3、E4、E5、B3、C2R、C3、F1S、F2、H1、H2、H3は統合済み。
- 進行中・未統合のOpenCode候補はない。G3（Pages自動コミット）、F3（PDFプレビュー）、D4（Workspace検索・チャット管理）は統合済み。新しい委任では実行記録の基準コミット・許可ファイル一覧を維持する。
- E2Eは外部SSDの `run-7a6w1_pp/e2e` の別端末で実行。3タブとノート作成・再起動再表示が通過。BitrigプレビューでURLの保存先・Archive・ピン留め・日本語ページを操作した。
- G3/F3/D4/P1/C4/F4/G4は統合・専用E2E済み。未検証は変更履歴の上限と共有/保護時の復元拒否、URLカードの取得失敗・Dynamic Type・ダークモード、ページ移動の未分類/共有拒否、PDFの通常取り込み経由、グリッド複数選択、多数データ性能、実機、実LLM/実ネットワーク。
- 次はPagesの編集コマンド、添付・参照・AI提案と適用、ソース別の詳細プレビュー、共有境界と取り込みの全経路検証。H2はグリッドの複数選択、多数データ性能、実機、実LLM/実ネットワークが未検証。
- 構造改修 R1–R5 を実装。`docs/KNOWLEDGE_WORKSPACE_STRUCTURE.md` を正とする。
- 未実行: 更新したE2E一式（3タブ、アーカイブ、所属可視性、プロジェクト変更確認）、
  実機/シミュレータのスクリーンショット、VoiceOver・Dynamic Type・Reduce Motion、
  実LLM/実ネットワーク。`ProjectFilePickerSheet` の複数種別追加と削除復元のE2Eは追加が必要。
- main のブランド統合をマージ済み。プロジェクト一覧は `MemoraProjectCover` を使用。
  ブランドラボのアイコン検査を現行の `Image(icon:size:)` に修正した。
