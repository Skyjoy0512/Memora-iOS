@main
struct SettingsNavigationChecks {
  static func main() {
    let categories = SettingsCategory.allCases
    precondition(Set(categories) == [.transcription, .voice, .recorderDevice, .aiModel,
      .summaryStyle, .askAIMemory, .integrations, .workspace, .appearance, .privacy,
      .data, .recentlyDeleted, .about, .diagnostics])
    precondition(Set(categories.map(\.id)).count == categories.count)
    precondition(Set(categories.map(\.title)).count == categories.count)
    precondition(SettingsCategory.groups == ["録音", "AI", "つながり", "このiPhone", "サポート"])
    precondition(categories.filter { $0.group == "録音" }.map(\.title) == ["文字起こし", "話者と声", "録音デバイス"])
    precondition(categories.filter { $0.group == "AI" }.map(\.title) == ["使うAI", "要約のしかた", "Ask AIの記憶とスキル"])
    precondition(categories.filter { $0.group == "つながり" }.map(\.title) == ["連携サービス", "ワークスペースと共有"])
    precondition(categories.filter { $0.group == "このiPhone" }.map(\.title) == ["表示と触覚", "ロックと外部送信", "容量とバックアップ", "最近削除した項目"])
    precondition(categories.filter { $0.group == "サポート" }.map(\.title) == ["ヘルプ・規約・ライセンス", "診断とプレビュー"])
    precondition(categories.last == .diagnostics)
    precondition(categories.allSatisfy { !$0.icon.rawValue.isEmpty })
    precondition(MemoraIconMetrics.glyph == 20)
    precondition(MemoraIconMetrics.slot >= MemoraIconMetrics.glyph)
    precondition(MemoraIconMetrics.touchTarget >= 44)
    print("SettingsNavigationChecks passed: 14 distinct topics in five groups, diagnostics last, common icon and touch metrics")
  }
}
