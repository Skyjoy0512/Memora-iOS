import Foundation

extension MemoraModel {
  /// The note an instruction is tried on: the one it was opened from, or the
  /// newest one that has words in it.
  func summaryTrialNote(preferred id: UUID?) -> Meeting? {
    guard currentTeamID == nil else { return nil }
    func hasWords(_ meeting: Meeting) -> Bool {
      meeting.transcript.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
    if let note = id.flatMap({ meeting(id: $0) }), hasWords(note) { return note }
    return meetings.filter(hasWords).max { $0.createdAt < $1.createdAt }
  }

  /// Makes a summary with an instruction that is not saved yet and only shows
  /// it. The note, its versions and its tasks are left as they are.
  func trySummaryInstruction(_ template: SummaryMarketTemplate, on meetingID: UUID) async -> Result<String, AIAnswerFailure> {
    guard let note = meeting(id: meetingID), currentTeamID == nil, !isRestoring else { return .failure(.cancelled) }
    let configuration = summaryConfiguration(for: defaultSummaryEngineChoice)
    let engine = AIEngineService.effectiveEngine(configuration.engine)
    let usesCloud = engine == .cloud || engine == .memora
    let fingerprint = SummaryJobFingerprint.make(note)
    let workspace = aiWorkspaceGeneration
    // Pressing the button is the person's own request, as in the summary sheet.
    guard !usesCloud || RecordAccessPolicy.allowsSummary(note.effectivePrivacy, userInitiated: true) else {
      return .failure(.cancelled)
    }
    var input = MeetingSummaryInput(title: note.displayTitle, date: note.createdAt, duration: note.duration,
      participantNames: usesCloud ? [] : (note.participantIDs ?? []).compactMap { person(id: $0)?.name },
      transcript: note.transcript, template: .market(template),
      glossary: processingVocabulary(external: usesCloud), preferences: summaryPreferences)
    input.operationID = UUID().uuidString
    let result = await MeetingSummarizer.summarize(input, engine: configuration.engine, llm: configuration.llm,
      authorize: { [weak self] in
        guard let self, !Task.isCancelled, self.aiWorkspaceGeneration == workspace, self.currentTeamID == nil,
              let current = self.meeting(id: meetingID), SummaryJobFingerprint.make(current) == fingerprint else { return false }
        return !usesCloud || RecordAccessPolicy.allowsSummary(current.effectivePrivacy, userInitiated: true)
      }, progress: { _ in })
    return result.map(\.markdown)
  }

  enum SummaryInstructionEdit: String, Sendable {
    case shorten, tidy

    var request: String {
      let action = self == .shorten ? "半分くらいの長さに短くしてください。" : "読みやすい順番に整えてください。"
      return "次の文は、会議のまとめ方の指示です。意味と、指定された項目・長さ・順番を変えずに、\(action)書いてない条件は足さないでください。直した指示の文だけを返してください。"
    }
  }

  /// Rewrites the instruction itself. No note is sent.
  func editSummaryInstruction(_ text: String, _ edit: SummaryInstructionEdit) async -> Result<String, AIAnswerFailure> {
    let configuration = summaryConfiguration(for: defaultSummaryEngineChoice)
    let result = await AIEngineService.answer(engine: configuration.engine, llm: configuration.llm,
      question: edit.request, scopeLabel: "まとめ方の指示", context: text, history: "",
      authorize: { !Task.isCancelled })
    switch result {
    case .answer(let answer):
      let edited = answer.trimmingCharacters(in: .whitespacesAndNewlines)
      return edited.isEmpty ? .failure(.empty) : .success(edited)
    case .failure(let failure):
      return .failure(failure)
    }
  }
}
