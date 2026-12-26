import Foundation

/// Presentation model for 「要約のもと」. Rows come from the stored summary
/// arrays and facts, and a source appears only when a saved quote resolves in
/// the still-matching transcript. Nothing is guessed when a source is absent.
enum SummaryExtractionModel {
  struct Source: Equatable {
    var segmentID: UUID
    var time: TimeInterval
    var speaker: String
  }

  struct Row: Identifiable {
    var id: String
    var text: String
    var fact: SummaryKnowledge.Fact?
    var task: MemoraTask?
    var isUserEdited: Bool
    var source: Source?
    var dueText: String?

    var metadata: String? {
      var parts: [String] = []
      if let source {
        let speaker = source.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
        let time = MemoraFormat.duration(source.time)
        parts.append(speaker.isEmpty ? time : "\(time) \(speaker)")
      }
      if let dueText, !dueText.isEmpty { parts.append(dueText) }
      if isUserEdited { parts.append("自分で直した") }
      return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
  }

  struct Section: Identifiable {
    enum Kind: String { case decisions, tasks, openQuestions }
    var kind: Kind
    var title: String
    var rows: [Row]
    var id: Kind { kind }
  }

  struct Presentation {
    var sections: [Section]
    var remainingFacts: [SummaryKnowledge.Fact]
  }

  static func make(
    meeting: Meeting,
    knowledge: SummaryKnowledge?,
    tasks: [MemoraTask],
    allowsSource: Bool
  ) -> Presentation {
    let facts = (knowledge?.facts ?? []).filter { $0.status.isVisible }
    var usedFactIDs: Set<String> = []

    let decisionFacts = facts.filter { $0.category == .decision || $0.category == .agreement }
    var decisionRows = decisionFacts.map { row(for: $0, meeting: meeting, allowsSource: allowsSource) }
    usedFactIDs.formUnion(decisionFacts.map(\.id))
    let decisionKeys = Set(decisionFacts.map { normalized($0.content) })
    for (index, item) in meeting.decisions.enumerated() where !decisionKeys.contains(normalized(item)) {
      decisionRows.append(Row(id: "decision-\(index)", text: item, fact: nil, task: nil,
                              isUserEdited: false, source: nil, dueText: nil))
    }

    let questionFacts = facts.filter { $0.category == .openQuestion }
    var questionRows = questionFacts.map { row(for: $0, meeting: meeting, allowsSource: allowsSource) }
    usedFactIDs.formUnion(questionFacts.map(\.id))
    let questionKeys = Set(questionFacts.map { normalized($0.content) })
    for (index, item) in meeting.openQuestions.enumerated() where !questionKeys.contains(normalized(item)) {
      questionRows.append(Row(id: "openQuestion-\(index)", text: item, fact: nil, task: nil,
                              isUserEdited: false, source: nil, dueText: nil))
    }

    let actionFacts = facts.filter { $0.category == .action }
    var taskRows: [Row] = []
    for task in tasks {
      let matched = actionFacts.first { normalized($0.content) == normalized(task.title) }
        ?? actionFacts.first { normalized($0.content).contains(normalized(task.title)) && normalized(task.title).count >= 4 }
      if let matched { usedFactIDs.insert(matched.id) }
      let source = matched.flatMap { resolvedSource(for: $0, meeting: meeting, allowsSource: allowsSource) }
      let due = task.dueDate.map { MinutesDateFormat.shortDate($0) }
      taskRows.append(Row(
        id: "task-\(task.id)",
        text: task.title,
        fact: matched,
        task: task,
        isUserEdited: matched?.origin == .user,
        source: source,
        dueText: due
      ))
    }

    let remaining = facts.filter { !usedFactIDs.contains($0.id) }
    return Presentation(
      sections: [
        Section(kind: .decisions, title: "決まったこと", rows: decisionRows),
        Section(kind: .tasks, title: "タスク", rows: taskRows),
        Section(kind: .openQuestions, title: "まだ決まっていないこと", rows: questionRows)
      ],
      remainingFacts: remaining
    )
  }

  private static func row(
    for fact: SummaryKnowledge.Fact,
    meeting: Meeting,
    allowsSource: Bool
  ) -> Row {
    Row(
      id: "fact-\(fact.id)",
      text: fact.content,
      fact: fact,
      task: nil,
      isUserEdited: fact.origin == .user,
      source: resolvedSource(for: fact, meeting: meeting, allowsSource: allowsSource),
      dueText: nil
    )
  }

  static func resolvedSource(
    for fact: SummaryKnowledge.Fact,
    meeting: Meeting,
    allowsSource: Bool
  ) -> Source? {
    guard allowsSource else { return nil }
    for reference in fact.sourceReferences ?? [] {
      guard let id = UUID(uuidString: reference.sourceSegmentID),
            let segment = meeting.transcript.first(where: { $0.id == id }),
            segment.text.contains(reference.quote) else { continue }
      return Source(segmentID: segment.id, time: segment.timestamp, speaker: segment.speaker)
    }
    return nil
  }

  private static func normalized(_ text: String) -> String {
    let folded = text.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "ja_JP"))
    return folded
      .split(whereSeparator: \.isWhitespace)
      .joined()
      .trimmingCharacters(in: CharacterSet(charactersIn: "。."))
  }
}
