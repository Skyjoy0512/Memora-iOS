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
    if let template = resolvedTemplate {
      let isBuiltIn = isBuiltInTemplate(template.id)
      let isAdded = isBuiltIn || model.isTemplateAvailable(template.id)
      let isDefault = model.defaultSummaryChoice.id == template.id
      let canUnsetDefault = isDefault && !isBuiltIn && model.defaultTemplateID == template.id
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.section) {
          header(template)

          if !template.detail.isEmpty {
            Text(template.detail)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineSpacing(MemoraTypography.readingLineSpacing)
              .fixedSize(horizontal: false, vertical: true)
              .memoraEnter()
          }

          itemsSection(template)
          infoCard(template, isDefault: isDefault, isAdded: isAdded)

          if !template.focus.isEmpty {
            VStack(alignment: .leading, spacing: MemoraSpacing.md) {
              Text("注目すること")
                .font(MemoraTypography.sectionHeading)
                .foregroundStyle(MemoraPalette.textPrimary)
                .accessibilityAddTraits(.isHeader)
              Text(template.focus)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineSpacing(MemoraTypography.readingLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            }
            .memoraEnter()
          }

          if template.includesActions {
            VStack(alignment: .leading, spacing: MemoraSpacing.md) {
              Text("アクションアイテム")
                .font(MemoraTypography.sectionHeading)
                .foregroundStyle(MemoraPalette.textPrimary)
                .accessibilityAddTraits(.isHeader)
              Text("会議で示された担当と期限を整理し、タスクに追加します。")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .memoraEnter()
          }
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
            if canUnsetDefault {
              model.useOccupationSummaryTemplates()
            } else {
              if !isAdded { model.installTemplate(template.id) }
              model.setDefaultSummaryTemplate(template.id)
            }
          } label: {
            Text(canUnsetDefault ? "自動生成の既定を解除" : "自動生成に使用")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 52))
          .accessibilityIdentifier("marketplace.detail.useTemplate")
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle("テンプレート")
      .navigationBarTitleDisplayMode(.inline)
      .tint(MemoraPalette.textPrimary)
      .navigationBarBackButtonHidden(isMarketplaceSheet)
      .memoraBackButton(!isMarketplaceSheet)
      .memoraScreenEntrance()
      .toolbar {
        if isMarketplaceSheet {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
          }
        }
        ToolbarActionItem(usesSystemBackground: true) {
          ShareLink(item: MarketplaceDefinition(template: template).shareText) {
            ToolbarActionLabel("テンプレートを共有", icon: .squareAndArrowUp)
          }
        }
        ToolbarActionGap()
        ToolbarActionItem { templateActions(template: template, isAdded: isAdded, isBuiltIn: isBuiltIn) }
      }
      .sheet(isPresented: $publishes) { CommunityPublishSheet(definition: .init(template: template)) }
      .sheet(item: $editing) { SummaryTemplateEditor(template: $0) }
      .confirmationDialog("「\(template.title)」を削除しますか？", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
        Button("削除", role: .destructive) {
          model.deleteCustomTemplate(template.id)
          dismiss()
        }
        Button("やめる", role: .cancel) {}
      } message: { Text("作成済みの要約はそのまま残ります。") }
    } else {
      MemoraEmptyState(
        illustration: .search,
        title: "テンプレートが見つかりません"
      )
    }
  }

  private func header(_ template: SummaryMarketTemplate) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.xl) {
      MemoraDrawnTemplateThumb(choice: .market(template), width: 82)
        .frame(width: 116, height: 140)
        .background(MemoraPalette.selection,
                    in: RoundedRectangle(cornerRadius: MemoraSpacing.xl, style: .continuous))
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(template.title)
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
        Text("提供: \(template.isCustom ? "マイテンプレート" : "Memora")")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .memoraEnter()
  }

  @ViewBuilder
  private func itemsSection(_ template: SummaryMarketTemplate) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text(template.usesPrompt ? "プロンプト" : "まとめる項目")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)

      if template.usesPrompt {
        Text(template.prompt)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineSpacing(MemoraTypography.readingLineSpacing)
          .fixedSize(horizontal: false, vertical: true)
          .padding(MemoraSpacing.lg)
          .frame(maxWidth: .infinity, alignment: .leading)
          .memoraCard()
      } else if template.sections.isEmpty {
        MemoraEmptyNote("まとめる項目はありません")
      } else {
        VStack(spacing: 0) {
          ForEach(Array(template.sections.enumerated()), id: \.offset) { index, section in
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
              Text("\(index + 1)")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(minWidth: MemoraSpacing.lg, alignment: .leading)
              Text(section)
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
            }
            .padding(.vertical, MemoraSpacing.md)
            if index < template.sections.count - 1 {
              MemoraRowDivider()
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .memoraCard()
      }
    }
    .memoraEnter()
  }

  private func infoCard(_ template: SummaryMarketTemplate, isDefault: Bool, isAdded: Bool) -> some View {
    VStack(spacing: 0) {
      infoRow("カテゴリー", value: template.category.title)
      MemoraRowDivider()
      infoRow("タスク抽出", value: template.includesActions ? "あり" : "なし")
      MemoraRowDivider()
      infoRow("利用状況", value: isDefault ? "自動生成の既定" : isAdded ? "追加済み" : "未追加")
      MemoraRowDivider()
      infoRow("提供", value: template.isCustom ? "マイテンプレート" : "Memora")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .memoraCard()
    .memoraEnter()
  }

  private func infoRow(_ title: String, value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(value)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .multilineTextAlignment(.trailing)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
  }

  private func isBuiltInTemplate(_ id: String) -> Bool {
    SummaryTemplateChoice.builtInChoices.contains { $0.id == id } || id == SummaryTemplateChoice.adaptive.id
  }

  private var resolvedTemplate: SummaryMarketTemplate? {
    if let custom = model.customTemplates.first(where: { $0.id == templateID }) { return custom }
    if let market = SummaryTemplateCatalog.template(id: templateID) { return market }
    guard let choice = model.summaryChoice(templateID) else { return nil }
    if case .market(let template) = choice { return template }
    let profile = choice.extractionProfile
    return SummaryMarketTemplate(
      id: choice.id,
      title: choice.title,
      detail: choice.detail,
      symbol: choice.symbol,
      lead: choice.title,
      category: .meetings,
      sections: profile.extractionFocus,
      focus: profile.presentationPreferences,
      includesActions: !profile.actionExtractionPolicy.contains("空配列"),
      isCustom: false
    )
  }

  private func templateActions(template: SummaryMarketTemplate, isAdded: Bool, isBuiltIn: Bool) -> some View {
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
        if !isBuiltIn {
          if isAdded {
            Button("要約の選択肢から外す", icon: .minusCircle, role: .destructive) {
              model.uninstallTemplate(template.id)
            }
          } else {
            Button("要約の選択肢に追加", icon: .plus) { model.installTemplate(template.id) }
              .accessibilityIdentifier("marketplace.detail.addTemplate")
          }
        }
      }
    } label: {
      ToolbarActionLabel("テンプレートの操作", icon: .ellipsis)
    }
    .accessibilityLabel("テンプレートの操作")
  }
}
