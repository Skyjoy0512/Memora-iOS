import SwiftUI

/// Chooses which AI writes the summary, reached from the AI row in the
/// summary sheet. Names stay the same as the existing Picker options.
struct SummaryEnginePickerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Binding var engineChoice: SummaryEngineChoice?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 0) {
          row(title: "設定に従う（\(model.aiEngine.shortLabel)）", choice: .settings)
          row(title: "端末内AI", choice: .onDevice)
          if !model.registeredLLMs.models.isEmpty {
            MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
          }
          ForEach(Array(model.registeredLLMs.models.enumerated()), id: \.element.id) { index, registered in
            row(title: registered.name, choice: .registered(registered.id))
            if index < model.registeredLLMs.models.count - 1 {
              MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
            }
          }
        }
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
      }
      .background(MemoraPalette.background)
      .navigationTitle("AI")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.medium, .large]))
    .memoraScreenEntrance()
  }

  private func row(title: String, choice: SummaryEngineChoice) -> some View {
    let selected = (engineChoice ?? model.defaultSummaryEngineChoice) == choice
    return Button {
      guard !selected else { dismiss(); return }
      InteractionFeedback.shared.send(.selection)
      engineChoice = choice
      dismiss()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
        Spacer(minLength: MemoraSpacing.sm)
        if selected {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MemoraSpacing.rowMinHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
