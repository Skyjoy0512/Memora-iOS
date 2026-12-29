@main
struct SettingsNavigationChecks {
  static func main() {
    let categories = SettingsCategory.allCases
    precondition(Set(categories) == [.transcription, .voice, .recorderDevice, .aiModel,
      .summaryStyle, .askAIMemory, .integrations, .workspace, .notifications, .appearance, .privacy,
      .data, .recentlyDeleted, .about, .diagnostics])
    precondition(Set(categories.map(\.id)).count == categories.count)
    precondition(Set(categories.map(\.title)).count == categories.count)
    precondition(SettingsCategory.groups == ["録音と要約", "AIとつながり", "このiPhone", "サポート"])
    precondition(SettingsCategory.overview.map(\.title) == ["文字起こし", "使うAI", "お知らせ", "容量とバックアップ"])
    precondition(SettingsCategory.overview.allSatisfy { $0.group == nil })
    precondition(categories.allSatisfy { ($0.group == nil) == SettingsCategory.overview.contains($0) })
    precondition(categories.filter { $0.group == "録音と要約" }.map(\.title) == ["話者と声", "録音デバイス", "要約のしかた"])
    precondition(categories.filter { $0.group == "AIとつながり" }.map(\.title) == ["Ask AIの記憶とスキル", "連携サービス", "ワークスペースと共有"])
    precondition(categories.filter { $0.group == "このiPhone" }.map(\.title) == ["明るさと震え", "ロックと外部送信", "最近削除した項目"])
    precondition(categories.filter { $0.group == "サポート" }.map(\.title) == ["ヘルプと規約", "診断とプレビュー"])
    precondition(categories.last == .diagnostics)
    precondition(categories.allSatisfy { !$0.icon.rawValue.isEmpty })
    precondition(MemoraIconMetrics.glyph == 20)
    precondition(MemoraIconMetrics.slot >= MemoraIconMetrics.glyph)
    precondition(MemoraIconMetrics.touchTarget >= 44)
    print("SettingsNavigationChecks passed: 15 distinct topics, four overview tiles and four groups, diagnostics last, common icon and touch metrics")
  }
}
