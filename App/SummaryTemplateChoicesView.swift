import SwiftUI

/// The full list of summary templates, reached from the 「ほかのテンプレート」
/// row. The row shows the drawn paper so the choice can be seen before it is
/// selected.
struct SummaryTemplateChoicesView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Binding var selection: SummaryTemplateChoice?
  var choices: [SummaryTemplateChoice]

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(spacing: 0) {
          row(choice: nil, title: "おまかせ", detail: "内容に合わせて選びます", isSelected: selection == nil)
          MemoraRowDivider(leadingInset: 76)
          ForEach(choices) { choice in
            row(choice: choice, title: choice.title, detail: choice.detail,
                isSelected: selection == choice)
              .id(choice.id)
            if choice.id != choices.last?.id {
              MemoraRowDivider(leadingInset: 76)
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.xs)
        .padding(.vertical, MemoraSpacing.sm)
      }
      .background(MemoraPalette.background)
      .navigationTitle("ほかのテンプレート")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .memoraScreenEntrance()
  }

  private func row(choice: SummaryTemplateChoice?, title: String, detail: String, isSelected: Bool) -> some View {
    Button {
      guard !isSelected else { return }
      InteractionFeedback.shared.send(.selection)
      selection = choice
      withAnimation(reduceMotion ? nil : MemoraMotion.control) {
        dismiss()
      }
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        MemoraDrawnTemplateThumb(choice: choice, width: 48)
          .padding(.top, MemoraSpacing.xxs)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title)
            .font(MemoraTypography.body.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if isSelected {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.vertical, MemoraSpacing.md)
      .padding(.horizontal, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}
