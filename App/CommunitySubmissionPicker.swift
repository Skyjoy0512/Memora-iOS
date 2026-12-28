import SwiftUI

struct CommunitySubmissionPicker: View {
  @Environment(MemoraModel.self) private var model
  @State private var selectedSkill: MemoraSkill?
  @State private var selectedTemplate: SummaryMarketTemplate?
  var body: some View {
    List {
      if model.customSkills.isEmpty && model.customTemplates.isEmpty {
        MemoraEmptyState(
          illustration: .tools,
          title: "公開する項目を作りましょう",
          message: "作成したスキルや要約テンプレートを選んで投稿できます。"
        )
      }
      Section {
        ForEach(model.customSkills) { skill in Button(skill.name) { selectedSkill = skill } }
      } header: { MemoraFormHeader { Text("マイスキル") } }
      Section {
        ForEach(model.customTemplates) { template in Button(template.title) { selectedTemplate = template } }
      } header: { MemoraFormHeader { Text("マイテンプレート") } }
    }
    .navigationTitle("投稿する項目").navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .sheet(item: $selectedSkill) { CommunityPublishSheet(definition: .init(skill: $0)) }
    .sheet(item: $selectedTemplate) { CommunityPublishSheet(definition: .init(template: $0)) }
  }
}
