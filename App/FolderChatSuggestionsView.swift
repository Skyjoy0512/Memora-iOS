import SwiftUI

/// Quiet prompt candidates shown in a folder chat. Choosing one sends through
/// the shared composer; a refusal leaves the question in the composer.
struct FolderChatSuggestionsView: View {
  @Environment(MemoraModel.self) private var model
  var suggestions: [FolderChatSuggestion]
  var scopeNote = "このフォルダの中だけを見て答えます"
  var onSelect: (FolderChatSuggestion) -> Void

  var body: some View {
    let hasInput = !model.composerDraft.isEmpty || model.composerAttachment != nil || !model.composerMentions.isEmpty
    let isDisabled = hasInput || model.isAIChatResponding
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("Memoraに聞く")
          .font(MemoraTypography.body.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Text(scopeNote)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .memoraEnter()
      if suggestions.isEmpty {
        Text("このフォルダにはまだノートがありません。録音や資料を追加すると、内容に合わせた質問の候補がここに表示されます。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("folder.chat.empty")
      } else {
        VStack(spacing: MemoraSpacing.sm) {
          ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
            QuestionCard(title: suggestion.text) {
              InteractionFeedback.shared.send(.tap)
              onSelect(suggestion)
              model.composerSubmitRequest = UUID()
            }
            .disabled(isDisabled)
            .accessibilityIdentifier("folder.chat.suggestion.\(index)")
          }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("folder.chat.suggestions")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.bottom, MemoraSpacing.sm)
  }
}
