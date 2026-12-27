import SwiftUI

/// Templates for everyday business conversations: recommendations for the
/// person's work, their own templates, and the full catalog.
struct SummaryTemplateMarketplaceView: View {
  @Environment(MemoraModel.self) private var model
  @State private var query = ""
  @State private var editing: SummaryMarketTemplate?

  var body: some View {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let recommendations = model.recommendedSummaryChoices.filter { Self.matches($0.title, $0.detail, trimmed) }
    let custom = model.customTemplates.filter { Self.matches($0.title, $0.detail, trimmed) }
    let allTemplates = SummaryTemplateCatalog.market.filter { Self.matches($0.title, $0.detail, trimmed) }
    let hasResults = !recommendations.isEmpty || !custom.isEmpty || !allTemplates.isEmpty

    MemoraForm {
      Section {
        HStack(spacing: MemoraSpacing.sm) {
          Image(icon: .magnifyingglass, size: 19)
            .foregroundStyle(MemoraPalette.textSecondary)
            .accessibilityHidden(true)
          TextField("テンプレートを検索", text: $query)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .submitLabel(.search)
          if !query.isEmpty {
            Button {
              query = ""
            } label: {
              Image(icon: .xmark, size: 16)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("検索を消す")
          }
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()
      }

      if !trimmed.isEmpty, !hasResults {
        Section {
          MemoraEmptyState(
            illustration: .tools,
            title: "見つかりませんでした",
            message: "別の語句で検索してください。"
          )
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
        }
      } else {
        if !recommendations.isEmpty {
          Section {
            ForEach(Array(recommendations.enumerated()), id: \.element.id) { _, choice in
              templateRow(choice: choice)
            }
          } header: {
            MemoraFormHeader {
              Text("仕事に合うもの")
                .font(MemoraTypography.sectionHeading)
                .foregroundStyle(MemoraPalette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            }
          }
        }

        if !custom.isEmpty {
          Section {
            ForEach(Array(custom.enumerated()), id: \.element.id) { _, template in
              templateRow(choice: .market(template))
            }
          } header: {
            MemoraFormHeader {
              sectionHeader("自分で作ったもの", count: custom.count)
            }
          }
        }

        if !allTemplates.isEmpty {
          Section {
            ForEach(Array(allTemplates.enumerated()), id: \.element.id) { _, template in
              templateRow(choice: .market(template))
            }
          } header: {
            MemoraFormHeader {
              sectionHeader("すべて", count: allTemplates.count)
            }
          }
        }
      }
    }
    .navigationTitle("テンプレート")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .primaryAction) {
        ToolbarIconButton("テンプレートを作る", icon: .plus) {
          createTemplate()
        }
      }
    }
    .sheet(item: $editing) { template in
      SummaryTemplateEditor(template: template)
    }
  }

  private func sectionHeader(_ title: String, count: Int) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: MemoraSpacing.sm)
      Text("\(count)件")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
  }

  private func templateRow(choice: SummaryTemplateChoice) -> some View {
    let isCurrent = model.defaultSummaryChoice.id == choice.id
    let isAdded = model.isTemplateAvailable(choice.id)
    return MemoraMenuLink {
      SummaryTemplateDetailView(templateID: choice.id)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        MemoraDrawnTemplateThumb(choice: choice, width: 36)
          .frame(width: 56, height: 56)
          .background(MemoraPalette.selection,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(choice.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          Text(choice.detail.isEmpty ? choice.processingLabel : choice.detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
        Spacer(minLength: MemoraSpacing.sm)
        if isCurrent {
          Text("使用中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: true, vertical: false)
        } else if !isAdded, choice.id != SummaryTemplateChoice.adaptive.id {
          Text("追加")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: true, vertical: false)
        }
      }
      .padding(.vertical, MemoraSpacing.xxs)
    }
    .accessibilityValue(isCurrent ? "使用中" : isAdded ? "追加済み" : "未追加")
    .memoraEnter()
  }

  private func createTemplate() {
    editing = SummaryMarketTemplate(
      id: "custom.\(UUID().uuidString)",
      title: "",
      detail: "",
      symbol: .docText,
      lead: "",
      isCustom: true
    )
  }

  private static func matches(_ title: String, _ detail: String, _ query: String) -> Bool {
    guard !query.isEmpty else { return true }
    return title.localizedCaseInsensitiveContains(query) || detail.localizedCaseInsensitiveContains(query)
  }
}
