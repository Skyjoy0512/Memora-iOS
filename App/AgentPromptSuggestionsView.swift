import SwiftUI

struct AgentPromptSuggestionsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var refusal: String?
  @State private var revealedSuggestionIDs: Set<String> = []
  var isComposing = false

  var body: some View {
    let baseline = model.agentPromptSuggestions
    let suggestions = model.hasRecentKnowledgeChanges
      ? [AgentPromptSuggestion.knowledge] + baseline
      : baseline
    let shown = Array(suggestions.prefix(typeSize.isAccessibilitySize ? 1 : 3))
    let hasDraft = !model.composerDraft.isEmpty || model.composerAttachment != nil || !model.composerMentions.isEmpty
    let showsSuggestions = !isComposing
    GeometryReader { proxy in
      let bottomInset = model.bottomContentClearance
      ScrollView {
        VStack(spacing: 0) {
          if typeSize.isAccessibilitySize {
            // Keep the heading and questions above the tall composer instead
            // of pushing them under it; the decorative mark is unnecessary.
            Text("なんでも聞いてください")
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
              .padding(.top, MemoraSpacing.xs)
              .padding(.bottom, MemoraSpacing.xs)
              .memoraEnter()
          } else {
            Spacer(minLength: MemoraSpacing.section)
            MemoraLoopingDrawing(name: "mark")
              .frame(width: MemoraBrandTokens.askAIEmptyStateSymbolWidth)
              .frame(maxWidth: .infinity)
              .accessibilityHidden(true)
              .memoraEnter()
            Text("なんでも聞いてください")
              .memoraCalmTitle(24)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .padding(.top, MemoraSpacing.xxl)
              .memoraEnter()
            Spacer(minLength: MemoraSpacing.section)
          }
          if showsSuggestions && !shown.isEmpty {
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              if let source = shown.first?.sourceTitle {
                Text("\(source) から")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
              }
              VStack(spacing: MemoraSpacing.sm) {
                ForEach(shown) { suggestion in
                  let isRevealed = revealedSuggestionIDs.contains(suggestion.id) || reduceMotion
                  VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                    AgentPromptSuggestionRow(suggestion: suggestion) {
                      InteractionFeedback.shared.send(.tap)
                      if suggestion.kind == .knowledge {
                        if !model.selectKnowledgeSuggestion() {
                          refusal = model.aiRequestRefusalMessage
                        }
                      } else if model.selectAgentSuggestion(suggestion) {
                        if !suggestion.sendsOnSelection { model.composerSubmitRequest = UUID() }
                      } else if suggestion.sendsOnSelection {
                        refusal = model.aiRequestRefusalMessage
                      }
                    }
                    if let source = suggestion.sourceTitle, source != shown.first?.sourceTitle {
                      Text(source)
                        .font(MemoraTypography.metadata)
                        .foregroundStyle(MemoraPalette.textSecondary)
                        .lineLimit(2)
                        .padding(.horizontal, MemoraSpacing.questionInset)
                    }
                  }
                  .opacity(isRevealed ? 1 : 0)
                  .offset(y: isRevealed ? 0 : 10)
                  .allowsHitTesting(isRevealed)
                  .accessibilityHidden(!isRevealed)
                  .disabled(model.isAIChatResponding || hasDraft)
                  .memoraEnter()
                }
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
        .frame(maxWidth: MemoraSpacing.readingWidth)
        .frame(maxWidth: .infinity)
      }
      .scrollBounceBehavior(.basedOnSize)
      .tracksRootTabScroll()
    }
    .task(id: revealKey(showsSuggestions: showsSuggestions, ids: shown.map(\.id))) {
      await revealSuggestions(shown, showsSuggestions: showsSuggestions)
    }
    .alert("送信できませんでした", isPresented: Binding(get: { refusal != nil }, set: { if !$0 { refusal = nil } })) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(refusal ?? "")
    }
  }

  private func revealKey(showsSuggestions: Bool, ids: [String]) -> String {
    "\(showsSuggestions)-\(reduceMotion ? 1 : 0)-\(ids.joined(separator: ","))"
  }

  @MainActor
  private func revealSuggestions(_ suggestions: [AgentPromptSuggestion], showsSuggestions: Bool) async {
    let ids = suggestions.map(\.id)
    guard showsSuggestions, !ids.isEmpty else {
      revealedSuggestionIDs = []
      return
    }
    if reduceMotion {
      revealedSuggestionIDs = Set(ids)
      return
    }
    revealedSuggestionIDs = []
    let animation: Animation? = reduceMotion ? nil : .easeOut(duration: 0.28)
    // Reveal from the bottom candidate upward so the three rows arrive in order.
    for id in ids.reversed() {
      guard !Task.isCancelled else { return }
      withAnimation(animation) { _ = revealedSuggestionIDs.insert(id) }
      try? await Task.sleep(for: .milliseconds(95))
    }
  }
}
