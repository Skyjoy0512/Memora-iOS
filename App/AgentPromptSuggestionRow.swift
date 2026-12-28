import SwiftUI

struct AgentPromptSuggestionRow: View {
  var suggestion: AgentPromptSuggestion
  var onSelect: () -> Void

  var body: some View {
    Button(action: onSelect) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(suggestion.title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        if let source = suggestion.sourceTitle {
          Text(source)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
      }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.sm)
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.bubble, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.bubble, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.bubble, style: .continuous))
    .accessibilityValue(suggestion.sourceTitle ?? "")
    .accessibilityHint(suggestion.sendsOnSelection ? "この依頼を送信します。" : "入力欄に提案を入れます。自動では送信しません。")
    .accessibilityIdentifier("ai.suggestion.\(suggestion.id)")
  }
}
