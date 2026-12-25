import SwiftUI

struct SummaryTemplateDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var templateID: String
  var isMarketplaceSheet = false
  @State private var editing: SummaryMarketTemplate?
  @State private var isConfirmingDelete = false
  @State private var publishes = false

  var body: some View {
    if let template = model.customTemplates.first(where: { $0.id == templateID })
      ?? SummaryTemplateCatalog.template(id: templateID) {
      let isAdded = model.isTemplateAvailable(template.id)
      let isDefault = !model.followsOccupationSummaryTemplates && model.defaultSummaryChoice.id == template.id
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.section) {
          MarketplaceDetailHero(item: .template(template), subtitle: "提供: \(template.isCustom ? "マイテンプレート" : "Memora")") { EmptyView() }
          if !template.detail.isEmpty { MarketplaceDescription(text: template.detail) }
          MarketplaceDetailFacts(fields: [
            ("カテゴリー", template.category.title), ("利用状況", isDefault ? "自動生成の既定" : isAdded ? "追加済み" : "未追加"),
            ("提供", template.isCustom ? "マイテンプレート" : "Memora"), ("タスク抽出", template.includesActions ? "あり" : "なし")
          ])
          TemplateArticleContent(template: template)
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xl)
        .padding(.bottom, MemoraSpacing.section)
        .frame(maxWidth: .infinity, alignment: .center)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        MarketplaceDetailFooter {
          Button {
            if isDefault { model.useOccupationSummaryTemplates() }
            else {
              if !isAdded { model.installTemplate(template.id) }
              model.setDefaultSummaryTemplate(template.id)
            }
          } label: {
            MarketplaceDetailActionLabel(title: isDefault ? "自動生成の既定を解除" : "自動生成に使用")
          }
          .accessibilityIdentifier("marketplace.detail.useTemplate")
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle("テンプレート")
      .navigationBarTitleDisplayMode(.inline)
      .tint(MemoraPalette.textPrimary)
      .navigationBarBackButtonHidden(isMarketplaceSheet)
      .toolbar {
        if isMarketplaceSheet {
          ToolbarActionItem(placement: .topBarLeading) {
            ToolbarIconButton("閉じる", icon: .chevronLeft) { dismiss() }
          }
        }
        ToolbarActionItem(usesSystemBackground: true) {
          ShareLink(item: MarketplaceDefinition(template: template).shareText) {
            ToolbarActionLabel("テンプレートを共有", icon: .squareAndArrowUp)
          }
        }
        ToolbarActionItem { templateActions(template: template, isAdded: isAdded) }
      }
      .sheet(isPresented: $publishes) { CommunityPublishSheet(definition: .init(template: template)) }
      .sheet(item: $editing) { SummaryTemplateEditor(template: $0) }
      .confirmationDialog("「\(template.title)」を削除しますか？", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
        Button("削除", role: .destructive) {
          model.deleteCustomTemplate(template.id)
          dismiss()
        }
        Button("キャンセル", role: .cancel) {}
      } message: { Text("作成済みの要約はそのまま残ります。") }
    } else {
      MemoraEmptyState(
        illustration: .search,
        title: "テンプレートが見つかりません"
      )
    }
  }

  private func templateActions(template: SummaryMarketTemplate, isAdded: Bool) -> some View {
    Menu {
      Button("コミュニティに投稿", icon: .squareAndArrowUp) { publishes = true }
      if template.isCustom {
        Button("編集", icon: .pencil) { editing = template }
        Button("削除", icon: .trash, role: .destructive) { isConfirmingDelete = true }
      } else {
        Button("これをもとに自分用を作る", icon: .squareAndPencil) {
          var copy = template
          copy.id = "custom.\(UUID().uuidString)"
          copy.title = "\(template.title)（自分用）"
          copy.isCustom = true
          editing = copy
        }
        if isAdded {
          Button("要約の選択肢から外す", icon: .minusCircle, role: .destructive) {
            model.uninstallTemplate(template.id)
          }
        } else {
          Button("要約の選択肢に追加", icon: .plus) { model.installTemplate(template.id) }
            .accessibilityIdentifier("marketplace.detail.addTemplate")
        }
      }
    } label: {
      ToolbarActionLabel("テンプレートの操作", icon: .ellipsis)
    }
    .accessibilityLabel("テンプレートの操作")
  }
}

private struct TemplateArticleContent: View {
  var template: SummaryMarketTemplate

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.section) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text(template.usesPrompt ? "プロンプト" : "まとめる項目").font(MemoraTypography.sectionHeading).accessibilityAddTraits(.isHeader)
        if template.usesPrompt {
          Text(template.prompt).memoraReadingText()
        } else {
          Text("概要").font(MemoraTypography.rowTitle)
          ForEach(template.sections, id: \.self) { section in
            Text(section).font(MemoraTypography.rowTitle)
          }
        }
        if template.includesActions {
          Text("アクションアイテム").font(MemoraTypography.rowTitle)
          Text("会議で示された担当と期限を整理し、タスクに追加します。")
            .memoraReadingText()
            .foregroundStyle(.secondary)
        }
      }
      if !template.focus.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("注目すること").font(MemoraTypography.sectionHeading)
          Text(template.focus).memoraReadingText()
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .textSelection(.enabled)
  }
}
