import SwiftUI

/// Quiet prompt candidates shown in an empty folder chat. Choosing one only
/// stages the text in the shared composer; sending creates the first chat.
struct FolderChatSuggestionsView: View {
  var suggestions: [FolderChatSuggestion]
  var onSelect: (FolderChatSuggestion) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if suggestions.isEmpty {
        Text("このフォルダにはまだ記録がありません。録音や資料を追加すると、内容に合わせた質問の候補がここに表示されます。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("folder.chat.empty")
      } else {
        Text("質問の候補")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
            Button {
              InteractionFeedback.shared.send(.selection)
              onSelect(suggestion)
            } label: {
              HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
                Text(suggestion.text)
                  .font(MemoraTypography.secondary)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .multilineTextAlignment(.leading)
                  .fixedSize(horizontal: false, vertical: true)
                  .frame(maxWidth: .infinity, alignment: .leading)
                Image(icon: .arrowUpRight, size: MemoraIconMetrics.accessory)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .accessibilityHidden(true)
              }
              .padding(.vertical, MemoraSpacing.sm)
              .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(MemoraQuietButtonStyle())
            .accessibilityHint("入力欄に提案を入れます。自動では送信しません。")
            .accessibilityIdentifier("folder.chat.suggestion.\(index)")
            if index < suggestions.count - 1 { MemoraRowDivider() }
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("folder.chat.suggestions")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.top, MemoraSpacing.lg)
  }
}
