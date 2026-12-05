# Knowledge Workspace

**Intelligence, accumulated.** ソースを保存するたびに、ローカルで検索・引用できる知識が増える。

| 段階 | 完了条件 |
| --- | --- |
| 1. ソース | 参考資料の全入口で要約呼び出しゼロ。原文と取得範囲を保存・検索でき、明示要約と録音の議事録は引き続き利用できる |
| 2. Workspace | Libraryとメニューから開き、チャット／成果物／ソースを固定順で表示。既存チャット・資料・タスク・画像への導線と共通入力を保持 |
| 3. Knowledge | 単一のソースと複数のローカル参照。元データ削除と参照解除を分離し、索引・権限・引用・復元を検証 |
| 4. Library | 全形式を検索・フィルターでき、リストとグリッドを永続化。表示内容は実データと非同期プレビューから供給 |
| 5. Pages | 空白ページから速やかに編集でき、添付・IME・Undo・自動保存・同意付きAI編集・引用が保存モデルとつながる |

統合順はソース → ソースUX → 共通参照/RAG → Workspace → Library → Pages。実装の詳細は [設計](ARCHITECTURE.md)、各ゲートの結果は [検証](TEST_MATRIX.md)、再開は [引き継ぎ](HANDOFF.md) に記録する。

参考は [Googleのソース管理](https://support.google.com/gemininotebook/answer/16215270) と [Microsoft Copilot Library](https://support.microsoft.com/en-us/microsoft-365-copilot/get-started-with-microsoft-365-copilot-library)、[Pages](https://support.microsoft.com/en-us/microsoft-365-copilot/how-microsoft-365-copilot-pages-works)。Memoraの3タブ、配色、Lucide、既存Glassとモーションをデザインの基準とする。
