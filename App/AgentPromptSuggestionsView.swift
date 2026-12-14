import SwiftUI

struct AgentPromptSuggestionsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var refusal: String?
  var isComposing = false

  var body: some View {
    let baseline = model.agentPromptSuggestions
    let suggestions = model.hasRecentKnowledgeChanges
      ? [AgentPromptSuggestion.knowledge] + baseline
      : baseline
    let showsSuggestions = !isComposing && model.composerDraft.isEmpty && model.composerAttachment == nil
    GeometryReader { proxy in
      let bottomInset = model.bottomContentClearance
      ScrollView {
        VStack(spacing: 0) {
          if typeSize.isAccessibilitySize {
            Color.clear.frame(height: MemoraSpacing.xl)
          } else {
            Spacer(minLength: MemoraSpacing.section)
          }
          MemoraSymbol(width: MemoraBrandTokens.askAIEmptyStateSymbolWidth)
            .opacity(0.26)
            .accessibilityHidden(true)
          if typeSize.isAccessibilitySize {
            Color.clear.frame(height: MemoraSpacing.lg)
          } else {
            Spacer(minLength: MemoraSpacing.section)
          }
          if showsSuggestions && !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              ForEach(suggestions.prefix(typeSize.isAccessibilitySize ? 2 : 3)) { suggestion in
                AgentPromptSuggestionRow(suggestion: suggestion) {
                  InteractionFeedback.shared.send(.selection)
                  if suggestion.kind == .knowledge {
                    if !model.selectKnowledgeSuggestion() {
                      refusal = model.aiRequestRefusalMessage
                    }
                  } else if !model.selectAgentSuggestion(suggestion), suggestion.sendsOnSelection {
                    refusal = model.aiRequestRefusalMessage
                  }
                }
                .disabled(model.isAIChatResponding)
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ai.agentSuggestions")
          }
        }
        .frame(minHeight: max(0, proxy.size.height - bottomInset))
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, bottomInset)
        .frame(maxWidth: MemoraSpacing.messageWidth)
        .frame(maxWidth: .infinity)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
    .alert("送信できませんでした", isPresented: Binding(get: { refusal != nil }, set: { if !$0 { refusal = nil } })) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(refusal ?? "")
    }
  }
}
