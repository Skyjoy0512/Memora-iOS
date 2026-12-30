import SwiftUI

struct AgentPromptSuggestionRow: View {
  var suggestion: AgentPromptSuggestion
  var onSelect: () -> Void

  var body: some View {
    QuestionCard(title: String(localized: suggestion.title), action: onSelect)
      .accessibilityIdentifier("ai.suggestion.\(suggestion.id)")
  }
}
