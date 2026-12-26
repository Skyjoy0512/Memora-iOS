import SwiftUI

struct SummaryStyleSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage(MemoraModel.autoSummaryAfterTranscriptionKey) private var autoSummaryAfterTranscription = false
  @AppStorage("memora.summary.sectionOrder.v1") private var sectionOrderRaw = "decisions,tasks,questions"

  private let styleChoices: [SummaryTemplateChoice?] = [nil] + SummaryTemplateChoice.builtInChoices

  var body: some View {
    @Bindable var model = model
    let recordedIDs = orderedSectionIDs

    MemoraForm {
      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          SummaryTemplateMarketplaceView()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Text("テンプレート")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(templateRowValue)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          OccupationSelectionView()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Text("仕事・活動")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(model.occupationSummary)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()
      } header: {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: MemoraSpacing.sm) {
              ForEach(Array(styleChoices.enumerated()), id: \.element) { index, item in
                styleChoiceCell(item, delay: Double(index) * 0.12)
              }
            }
            .padding(.horizontal, MemoraSpacing.xxs)
          }
          .scrollIndicators(.hidden)
          .padding(.bottom, MemoraSpacing.md)

          SettingsSectionTitle("詳しさ")
            .padding(.bottom, MemoraSpacing.md)

          MemoraSectionPicker(
            items: SummaryLength.allCases,
            selection: $model.summaryPreferences.length,
            title: \.title,
            compact: true,
            showsTrack: true
          )
          .padding(.bottom, MemoraSpacing.xs)
        }
        .memoraEnter()
      }

      Section {
        Toggle("文字起こしのあと、すぐ要約する", isOn: $autoSummaryAfterTranscription)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .memoraEnter()
        Toggle("仕事・活動に合わせる", isOn: Binding {
          model.followsOccupationSummaryTemplates
        } set: { follows in
          if follows { model.useOccupationSummaryTemplates() }
          else { model.setDefaultSummaryTemplate(model.defaultSummaryChoice.id) }
        })
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .memoraEnter()
      }

      Section {
        ForEach(recordedIDs, id: \.self) { id in
          Text(sectionTitle(id))
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
        .onMove { offsets, destination in
          var ids = recordedIDs
          ids.move(fromOffsets: offsets, toOffset: destination)
          sectionOrderRaw = ids.joined(separator: ",")
        }
      } header: {
        SettingsSectionTitle("出す順番")
      } footer: {
        Text("変えても、前の要約はそのままです。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .environment(\.editMode, .constant(.active))

      Section {
        Picker("表示順", selection: $model.summaryPreferences.displayOrder) {
          ForEach(SummaryPreferences.DisplayOrder.allCases, id: \.self) { order in
            Text(order.title).tag(order)
          }
        }
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      } header: {
        SettingsSectionTitle("詳細設定")
      }
    }
    .navigationTitle("要約のしかた")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
  }

  private var currentSelection: SummaryTemplateChoice? {
    model.followsOccupationSummaryTemplates ? nil : model.defaultSummaryChoice
  }

  private var templateRowValue: String {
    model.followsOccupationSummaryTemplates ? "おまかせ" : model.defaultSummaryChoice.title
  }

  private func styleChoiceCell(_ item: SummaryTemplateChoice?, delay: Double) -> some View {
    let isSelected = currentSelection == item
    return Button {
      guard !isSelected else { return }
      InteractionFeedback.shared.send(.selection)
      if let item {
        model.setDefaultSummaryTemplate(item.id)
      } else {
        model.useOccupationSummaryTemplates()
      }
    } label: {
      VStack(spacing: MemoraSpacing.sm) {
        MemoraDrawnTemplateThumb(choice: item, width: 56, delay: delay)
          .frame(width: 84, height: 100)
          .background(isSelected ? MemoraPalette.selection : Color.clear,
                      in: RoundedRectangle(cornerRadius: MemoraSpacing.lg + MemoraSpacing.xxs, style: .continuous))
          .overlay {
            if isSelected {
              RoundedRectangle(cornerRadius: MemoraSpacing.lg + MemoraSpacing.xxs, style: .continuous)
                .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
            }
          }
        Text(styleChoiceLabel(item))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
      }
      .frame(width: 84, alignment: .top)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityLabel(styleChoiceLabel(item))
  }

  private func styleChoiceLabel(_ item: SummaryTemplateChoice?) -> String {
    guard let item else { return "おまかせ" }
    switch item {
    case .builtIn(.detailedMinutes): return "時系列"
    default: return item.title
    }
  }

  private var orderedSectionIDs: [String] {
    let known = ["decisions", "tasks", "questions"]
    let saved = sectionOrderRaw.split(separator: ",").map(String.init).filter { known.contains($0) }
    var result = saved
    for id in known where !result.contains(id) { result.append(id) }
    return result
  }

  private func sectionTitle(_ id: String) -> String {
    switch id {
    case "decisions": "決まったこと"
    case "tasks": "次にすること"
    default: "まだ決まっていないこと"
    }
  }
}
