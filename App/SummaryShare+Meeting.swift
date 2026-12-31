import Foundation

extension SummaryShare {
  /// Everything a note can send, read from what is on its page. The person's
  /// own memo is kept apart, so it can never slip into the rest.
  static func make(meeting: Meeting, tasks: [MemoraTask], date: String, place: String? = nil, owner: String? = nil) -> SummaryShare {
    let own = tasks.filter { $0.meetingID == meeting.id }
    let projection = SummaryBodyProjection.make(markdown: meeting.summary, meeting: meeting, tasks: own)
    let details = SummaryNoteDetails.make(for: meeting)
    let presentation = meeting.activeSummaryVersion?.presentation
    let places = SummaryViewPlacement.make(presentation, statements: meeting.decisions + meeting.openQuestions, details: details)
    let parts = projection.displayParts

    func line(_ statement: String) -> Line {
      Line(text: statement, details: details.entries[statement]?.reasons.map { "\($0.label)：\($0.text)" } ?? [],
           view: places.attached[statement])
    }

    var share = SummaryShare(title: meeting.displayTitle, date: date, place: place, headline: presentation?.line)
    share.greeting = "お時間をいただき、ありがとうございました。話したことをまとめました。"
    share.overview = overview(parts.lead)
    share.cover = places.cover
    // The picture on the cover is also words in a mail, so it stays among the
    // chosen parts; a page draws it once, on its cover.
    share.views = [places.cover].compactMap { $0 } + places.opening
    share.decisions = unique(meeting.decisions).map(line)
    // A picture that says the same as a decision goes under it, not beside it.
    for (index, decision) in share.decisions.enumerated() where decision.view == nil {
      guard let match = share.views.firstIndex(where: { NoteContinuation.isSame($0.title, decision.text) }) else { continue }
      share.decisions[index].view = share.views.remove(at: match)
    }
    share.figures = (presentation?.figures ?? []).compactMap { item in
      guard let label = item.label, let value = item.value else { return nil }
      return Figure(label: label, value: value)
    }
    share.tasks = own.map { Line(text: homework($0, owner: owner)) }
    share.open = unique(meeting.openQuestions).map(line)
    // Lists written inside the text are already sent as lists.
    let listed = Set((share.decisions + share.open).map { MarkdownPlainText.inline($0.text) })
    share.topics = topics(parts.rest).compactMap { topic in
      let details = topic.details.filter { !listed.contains($0) }
      return topic.details.isEmpty || !details.isEmpty ? Line(text: topic.text, details: details) : nil
    }
    share.askNext = details.missing.map { Line(text: $0) }
    share.internalNotes = MarkdownPlainText.make(meeting.notes).components(separatedBy: "\n")
      .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "・■ 　")) }.filter { !$0.isEmpty }
      .map { Line(text: $0, isInternal: true) }
    return share
  }

  private static func unique(_ statements: [String]) -> [String] {
    var seen = Set<String>()
    return statements.filter { !$0.isEmpty && seen.insert($0).inserted }
  }

  /// "自分" means nothing to the person who receives it, so one's own homework
  /// carries the name from the profile.
  private static func homework(_ task: MemoraTask, owner: String?) -> String {
    let isMine = TaskOwnership.isMine(task, names: [owner].compactMap { $0 })
    let assignee = task.assignee?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let who = isMine ? owner ?? "自分" : assignee
    let due = task.dueDate.map { " " + MinutesDateFormat.shortDate($0) + "まで" } ?? ""
    return (who.isEmpty ? "" : who + "：") + task.title + due + (task.isCompleted ? "（済み）" : "")
  }

  /// The opening text without the document's own title.
  private static func overview(_ lead: String) -> String? {
    let text = lead.components(separatedBy: "\n").filter { !$0.hasPrefix("# ") }.joined(separator: "\n")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }

  /// One line for each heading, with what was said under it.
  private static func topics(_ markdown: String) -> [Line] {
    var result: [Line] = []
    for raw in MarkdownPlainText.make(markdown).components(separatedBy: "\n") {
      let text = raw.trimmingCharacters(in: CharacterSet(charactersIn: " 　"))
      guard !text.isEmpty else { continue }
      if text.hasPrefix("■ ") {
        result.append(Line(text: String(text.dropFirst(2))))
      } else {
        let body = text.trimmingCharacters(in: CharacterSet(charactersIn: "・→ "))
        if result.isEmpty { result.append(Line(text: body)) } else { result[result.count - 1].details.append(body) }
      }
    }
    return result
  }
}
