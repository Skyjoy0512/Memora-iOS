import SwiftUI

struct AgentPromptSuggestionRow: View {
  var suggestion: AgentPromptSuggestion
  var onSelect: () -> Void

  var body: some View {
    Button(action: onSelect) {
      Text(suggestion.title)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.xs)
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
