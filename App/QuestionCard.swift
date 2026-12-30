import SwiftUI

/// The one question pill used under a note, on the empty Ask AI start, in
/// folder chat and for follow-ups. The whole surface is the button; it only
/// presses in slightly and then sends immediately.
struct QuestionCard: View {
  var title: String
  var compact = false
  var action: () -> Void

  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(compact ? MemoraTypography.secondary : .callout)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, compact ? MemoraSpacing.questionCompactInset : MemoraSpacing.questionInset)
        .frame(maxWidth: .infinity, minHeight: compact ? MemoraSpacing.touchTarget : MemoraSpacing.rowMinHeight, alignment: .leading)
        .background(MemoraPalette.questionCardBackground,
                    in: RoundedRectangle(cornerRadius: compact ? MemoraRadius.questionCompact : MemoraRadius.question, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: compact ? MemoraRadius.questionCompact : MemoraRadius.question, style: .continuous))
    }
    .buttonStyle(QuestionCardButtonStyle())
    .opacity(isEnabled ? 1 : 0.45)
    .accessibilityLabel(title)
    .accessibilityHint("質問を送ります")
  }
}

private struct QuestionCardButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
      .animation(configuration.isPressed || reduceMotion ? MemoraMotion.press : MemoraMotion.release,
                 value: configuration.isPressed)
  }
}
