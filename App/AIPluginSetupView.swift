import SwiftUI

struct AIPluginSetupView: View {
  @Environment(MemoraModel.self) private var model
  var plugin: AIPlugin
  var isSheetRoot = false

  var body: some View {
    if let service = IntegrationCatalog.services.first(where: { $0.id == plugin.serviceID }) {
      IntegrationDetailView(service: service, isMarketplaceSheet: isSheetRoot)
    } else {
      MemoraForm {
        Section {
          Text(plugin.summary)
          Text(plugin.state.reason ?? "利用可能です。")
        }
        if plugin.id.hasPrefix("skill:") {
          MemoraMenuLink(dividerLeadingInset: 0) { SkillsView() } label: {
            SettingsLabel("スキルを設定", icon: .sliderHorizontal3)
          }
        } else if plugin.id.contains("search_web") || plugin.id.contains("deep_research") {
          MemoraMenuLink(dividerLeadingInset: 0) { WebResearchSettingsView() } label: {
            SettingsLabel("Web検索を設定", icon: .gCircle)
          }
        } else if let id = plugin.sourceID {
          MemoraMenuLink(dividerLeadingInset: 0) { ProjectSourceDetailView(sourceID: id) } label: {
            SettingsLabel("資料を確認", icon: .docText)
          }
        } else {
          MemoraMenuLink(dividerLeadingInset: 0) { AISettingsView() } label: {
            SettingsLabel("AI設定を確認", icon: .cpu)
          }
        }
      }
      .navigationTitle(plugin.name)
      .navigationBarTitleDisplayMode(.inline)
    }
  }
}
