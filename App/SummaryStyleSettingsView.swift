import SwiftUI

struct SummaryStyleSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage(MemoraModel.autoSummaryAfterTranscriptionKey) private var autoSummaryAfterTranscription = false
  @AppStorage(MeetingSummaryInput.usesMemoOutsideKey) private var usesMemoOutside = false
  @AppStorage("memora.summary.sectionOrder.v1") private var sectionOrderRaw = "decisions,tasks,questions"

  private let styleChoices: [SummaryTemplateChoice?] = [nil] + SummaryTemplateChoice.builtInChoices

  var body: some View {
    @Bindable var model = model
    let recordedKeys = SummaryPreferences.normalizedSectionOrder(model.summaryPreferences.sectionOrder)
    let jobRows = model.jobStatusRows
    let needsAction = jobRows.filter(\.needsUserAction).count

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
        MemoraFormHeader {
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

            Text("詳しさ")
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
      }

      Section {
        Toggle("文字起こしのあと、すぐ要約する", isOn: $autoSummaryAfterTranscription)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .tint(MemoraPalette.switchOn)
          .memoraEnter()
        Toggle("仕事・活動に合わせる", isOn: Binding {
          model.followsOccupationSummaryTemplates
        } set: { follows in
          if follows { model.useOccupationSummaryTemplates() }
          else { model.setDefaultSummaryTemplate(model.defaultSummaryChoice.id) }
        })
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .tint(MemoraPalette.switchOn)
        .memoraEnter()
      }

      Section {
        Toggle(isOn: $usesMemoOutside) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("外のAIにも、メモを読ませる")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("オフの時は、旗を付けた所だけを要約で大事にします")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .memoraFormRow()
        }
        .tint(MemoraPalette.switchOn)
        .accessibilityIdentifier("settings.summary.memoOutside")
        .memoraEnter()
      } footer: {
        MemoraFormFooter {
          Text("iPhoneの中のAIは、いつもメモを読んで要約します。メモは外へ出ません。")
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      TaskDraftSettingsSection()

      Section {
        ForEach(recordedKeys, id: \.self) { key in
          Text(key.title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
        .onMove { offsets, destination in
          var keys = recordedKeys
          keys.move(fromOffsets: offsets, toOffset: destination)
          let normalized = SummaryPreferences.normalizedSectionOrder(keys)
          model.summaryPreferences.sectionOrder = normalized
          sectionOrderRaw = normalized.map(\.rawValue).joined(separator: ",")
        }
      } header: {
        MemoraFormHeader {
          Text("出す順番")
        }
      } footer: {
        MemoraFormFooter {
        Text("変えても、前の要約はそのままです。")

        }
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

        MemoraMenuLink(dividerLeadingInset: 0) {
          JobsStatusView()
            .memoraBackButton()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Text("処理の状況")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(needsAction > 0 ? "要確認 \(needsAction)件" : jobRows.isEmpty ? "なし" : "\(jobRows.count)件")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.summary.jobs")
      } header: {
        MemoraFormHeader {
          Text("詳細設定")
        }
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
          .background(isSelected ? MemoraPalette.highlight : MemoraPalette.selection,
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

}
