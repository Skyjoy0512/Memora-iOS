import SwiftUI

struct MeetingQuestionSuggestionsView: View {
  @Environment(MemoraModel.self) private var model
  var meetingID: UUID
  @State private var preparedSnapshot: MeetingSummaryPosterSnapshot?
  @State private var questions: [String] = []

  var body: some View {
    let snapshot = MeetingSummaryPosterSnapshot(meetingID: meetingID, model: model)
    let hasInput = !model.composerDraft.isEmpty || model.composerAttachment != nil || !model.composerMentions.isEmpty
    let isDisabled = hasInput || model.isAIChatResponding
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      if let snapshot, preparedSnapshot == snapshot, !questions.isEmpty {
        Text("Memoraに聞く")
          .font(MemoraTypography.body.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
        VStack(spacing: MemoraSpacing.sm) {
          ForEach(Array(questions.enumerated()), id: \.offset) { index, question in
            QuestionCard(title: question) {
              guard model.stageMeetingQuestion(question, snapshot: snapshot) else { return }
              InteractionFeedback.shared.send(.tap)
              model.composerSubmitRequest = UUID()
            }
            .disabled(isDisabled)
            .accessibilityIdentifier("summary.question.\(index)")
          }
        }
      }
    }
    .task(id: snapshot) {
      guard let snapshot, !Task.isCancelled else { questions = []; preparedSnapshot = nil; return }
      let document = MeetingInfographicSample.resolve(snapshot)
      let prepared = MeetingQuestionSuggestions.make(summary: snapshot.summary, infographic: document)
      guard !Task.isCancelled, snapshot.isCurrent(in: model) else { return }
      questions = prepared
      preparedSnapshot = snapshot
    }
  }
}
