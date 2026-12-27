import SwiftUI

/// A long explanation stays readable at a glance in two lines and keeps the
/// full text available behind the shared "くわしく" control. Nothing is
/// discarded, and VoiceOver reaches both the visible summary and the action.
struct MemoraExpandableNote: View {
  var text: String
  @State private var isExpanded = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(text)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(isExpanded ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Button {
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          isExpanded.toggle()
        }
      } label: {
        Text(isExpanded ? "とじる" : "くわしく")
          .font(MemoraTypography.metadata.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint(isExpanded ? "詳しい説明を閉じます" : "詳しい説明を開きます")
    }
  }
}
