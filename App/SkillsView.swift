import SwiftUI
import UniformTypeIdentifiers

struct SkillsView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var query = ""
  @State private var editing: MemoraSkill?
  @State private var importing = false
  @State private var importFailure = false

  var body: some View {
    let skills = model.skillCatalog.filter {
      ToolsCatalogSearch.matches(query, fields: $0.searchFields)
    }
    MemoraForm {
      Section {
        ForEach(skills) { skill in
          MemoraMenuLink(dividerLeadingInset: 0) {
            SkillDetailView(skillID: skill.id)
          } label: {
            HStack(alignment: .center, spacing: MemoraSpacing.md) {
              VStack(alignment: .leading, spacing: 4) {
                Text(skill.name)
                Text(skill.summary).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
              }
              Spacer(minLength: MemoraSpacing.sm)
              if model.disabledSkillIDs.contains(skill.id) {
                Text("無効").font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
              }
            }
          }
        }
      } footer: {
        MemoraFormFooter {
        Text("依頼に合う補助手順を自動選択します。スキルは外部サービスへの接続や権限を追加しません。")

        }
      }
    }
    .searchable(text: $query, prompt: "スキルを検索")
    .memoraFloatingSearchChrome()
    .navigationTitle("スキル").navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .toolbar {
      ToolbarMenuActionItem {
        Menu {
          Button("手動で作成", icon: .squareAndPencil) {
            editing = .draft()
          }
          Button("Markdownを読み込む", icon: .docText) { importing = true }
        } label: { ToolbarMenuGlyph("スキルを追加", icon: .plus) }
      }
    }
    .sheet(item: $editing) { SkillEditorView(skill: $0) }
    .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .text], allowsMultipleSelection: false) { result in
      guard case .success(let urls) = result, let url = urls.first else { return }
      let allowed = Set(AgentTool.allCases.map(\.rawValue))
      Task {
        do {
          let text = try await Task.detached(priority: .userInitiated) { try MemoraSkillMarkdown.read(url) }.value
          editing = try MemoraSkillMarkdown.parse(text, allowedTools: allowed)
        } catch { importFailure = true }
      }
    }
    .alert("スキルを読み込めません", isPresented: $importFailure) { Button("閉じる", role: .cancel) {} } message: {
      Text("UTF-8のMarkdownにname・descriptionを含むメタデータと手順が必要です。最大32KBで、任意のコードや未登録ツールは追加できません。")
    }
  }
}
