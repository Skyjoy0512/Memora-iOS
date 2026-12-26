import SwiftUI

/// One thing waiting for a person on the Ask AI work side: a proposed change,
/// an open question or a draft mail. Every row opens the real screen that owns it.
struct AskAIWorkRow: View {
  var icon: MemoraIcon
  var title: String
  var subtitle: String
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
          if !subtitle.isEmpty {
            Text(subtitle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .lineLimit(2)
              .multilineTextAlignment(.leading)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(title)
    .accessibilityValue(subtitle)
  }
}
