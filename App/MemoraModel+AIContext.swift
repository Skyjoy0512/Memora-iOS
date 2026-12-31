import Foundation

extension MemoraModel {
  /// Assembles what a request would send. Pure, so a test can check that records
  /// outside the requested range are absent without calling an engine.
  ///
  /// One record carries its whole transcript when it fits. A wider range, or one
  /// too large to send whole, is cut into ~800-character spans: the high-scoring
  /// spans are kept in time order up to the engine's limit, and at most eight
  /// records are described.
  static func requestContent(
    for request: AIQuestionRequest,
    scopeLabel: String,
    allowedMeetings: [Meeting],
    tasks: [MemoraTask],
    history: String = "",
    personal: String = "",
    characterLimit: Int = AIEngineService.defaultContextCharacterLimit,
    attachmentContent: PreparedAIAttachment? = nil,
    prioritizesPassages: Bool = false,
    journalContext: JournalAnswerContext? = nil
  ) -> AIRequestContent {
    let question = request.effectiveQuestion
    let words = questionWords(in: question)
    let isJournal = journalContext != nil || { if case .journal = request.scope { return true }; return false }()

    // After the question, the budget is shared: the attachment may take at most
    // 40%, the recent exchanges at most 20%, and the records are guaranteed the
    // rest. What the first two do not use goes to the records, so a long
    // attachment can never crowd them out completely.
    let budgetAfterQuestion = max(0, characterLimit - question.count)
    let attachmentCap = budgetAfterQuestion * 2 / 5
    let historyCap = budgetAfterQuestion / 5
    var remaining = budgetAfterQuestion
    var notes: [String] = []

    // What Ask AI knows about the person comes first and takes at most a
    // sixth, so the records still get most of the room.
    let personalText = isJournal ? "" : String(personal.prefix(budgetAfterQuestion / 6))
    remaining = max(0, remaining - personalText.count)

    var attachmentText = ""
    var unsupportedNote: String?
    if let attachment = request.attachment {
      if let attachmentContent, attachmentContent.matches(attachment),
         attachmentContent.failure == nil, let text = attachmentContent.text, !text.isEmpty {
        let label = "添付「\(attachment.name)」:\n"
        let allowance = max(0, min(remaining, attachmentCap) - label.count)
        let kept = String(text.prefix(allowance))
        if kept.count < text.count {
          notes.append("添付「\(attachment.name)」は長いため、先頭のみ送信しました。")
        }
        attachmentText = label + kept
        remaining = max(0, remaining - attachmentText.count)
        if let notice = attachmentContent.notice { notes.append(notice) }
        if kept.isEmpty { unsupportedNote = "添付の本文を送る余地がありません。質問を短くしてください。" }
      } else {
        let reason = attachmentContent?.matches(attachment) == true ? attachmentContent?.failure : nil
        unsupportedNote = "添付「\(attachment.name)」の内容は送信していません。\(reason ?? "本文の読み込みを確認できませんでした。")"
      }
    }

    var historyText = ""
    if !isJournal, !history.isEmpty, remaining > 0 {
      let allowance = min(remaining, historyCap)
      let kept = Self.trailingHistory(history, budget: allowance)
      if kept.count < history.count {
        notes.append("これまでのやりとりが長いため、新しい方を優先して送信しました。")
      }
      historyText = kept
      remaining = max(0, remaining - historyText.count)
    }

    let built: (context: String, sources: [AIChatSource])
    let scopedMeetings = meetings(in: request.scope, from: allowedMeetings)
    let recordIDs = Set(scopedMeetings.map(\.id))
    let scopedTasks = isJournal ? [] : tasks.filter {
      request.scope.includesTask(parentRecordID: $0.meetingID, recordIDs: recordIDs)
    }
    switch request.scope {
    case .file:
      built = fileContext(meeting: scopedMeetings.first, words: words, characterLimit: remaining)
    case .space, .journal, .global:
      if let journalContext, !journalContext.isEmpty {
        let journalBudget = scopedMeetings.isEmpty ? remaining : remaining / 2
        let journalRendering = journalContext.rendered(budget: journalBudget, matching: words)
        let journalText = journalRendering.text
        if journalRendering.isPartial {
          notes.append("期間内の記録が多いため、一部だけ見ました。")
        }
        let recordBudget = max(0, remaining - journalText.count - (journalText.isEmpty ? 0 : 2))
        let records = libraryContext(
          meetings: scopedMeetings,
          tasks: scopedTasks,
          words: words,
          characterLimit: recordBudget,
          prioritizesPassages: prioritizesPassages
        )
        let context = [journalText, records.0].filter { !$0.isEmpty }.joined(separator: "\n\n")
        built = (context, records.1)
      } else {
        built = libraryContext(
          meetings: scopedMeetings,
          tasks: scopedTasks,
          words: words,
          characterLimit: remaining,
          prioritizesPassages: prioritizesPassages
        )
      }
    }

    var context = built.context
    if !personalText.isEmpty {
      context = personalText + "\n\n" + context
    }
    if !attachmentText.isEmpty {
      context += "\n\n\(attachmentText)"
    }

    return AIRequestContent(
      question: question,
      scopeLabel: scopeLabel,
      context: context,
      history: historyText,
      sources: built.sources,
      unsupportedAttachmentNote: unsupportedNote,
      contextNote: notes.isEmpty ? nil : notes.joined(separator: "\n"),
      attachmentCitations: AIAttachmentCitation.retained(attachmentContent?.attachmentCitations ?? [], in: attachmentText)
    )
  }

  /// The newest exchanges that fit the budget, kept whole where possible. A
  /// follow-up needs the turns just before it, so the start of the thread is what
  /// is dropped. An answer is multi-line, so exchanges are found from the
  /// "利用者:" / "回答:" turn starts rather than by counting lines. When even the
  /// latest exchange is too large, its question is kept whole and its answer is
  /// shortened with an ellipsis, so the newest question is never lost.
  static func trailingHistory(_ history: String, budget: Int) -> String {
    guard !history.isEmpty, budget > 0 else { return "" }
    if history.count <= budget { return history }

    let exchanges = historyExchanges(history)
    var kept: [[String]] = []
    var used = 0
    for exchange in exchanges.reversed() {
      let text = exchange.joined(separator: "\n")
      let cost = text.count + (kept.isEmpty ? 0 : 1)
      if used + cost <= budget {
        kept.append(exchange)
        used += cost
      } else if kept.isEmpty {
        kept.append(shorten(exchange, budget: budget))
        break
      } else {
        break
      }
    }
    return kept.reversed().map { $0.joined(separator: "\n") }.joined(separator: "\n")
  }

  /// Splits the thread into exchanges, each an array of its lines. A new exchange
  /// begins at a user turn, so multi-line answers stay with their question.
  static func historyExchanges(_ history: String) -> [[String]] {
    var exchanges: [[String]] = []
    var current: [String] = []
    for line in history.components(separatedBy: "\n") {
      if line.hasPrefix("利用者: "), !current.isEmpty {
        exchanges.append(current)
        current = []
      }
      current.append(line)
    }
    if !current.isEmpty {
      exchanges.append(current)
    }
    return exchanges
  }

  /// Keeps an exchange's question whole and trims its answer to what fits.
  static func shorten(_ exchange: [String], budget: Int) -> [String] {
    let answerStart = exchange.firstIndex { $0.hasPrefix("回答: ") } ?? exchange.count
    let question = exchange[..<answerStart].joined(separator: "\n")
    let answer = exchange[answerStart...].joined(separator: "\n")
    guard !answer.isEmpty else {
      return [String(question.prefix(budget))]
    }
    // One character is reserved for the newline between the two parts.
    let available = budget - question.count - 1
    guard available > 1 else {
      return [String(question.prefix(budget))]
    }
    return [question, String(answer.prefix(available - 1)) + "…"]
  }

  /// One record's own context: its digest plus as much of the transcript as fits.
  static func fileContext(
    meeting: Meeting?,
    words: [String],
    characterLimit: Int
  ) -> (String, [AIChatSource]) {
    guard let meeting else { return ("", []) }

    var lines: [String] = [
      "【資料1】会議: \(meeting.displayTitle)",
      "日付: \(meeting.createdAt.formatted(date: .numeric, time: .omitted))"
    ]
    let summaryExcerpt = RelevantTextWindow.text(meeting.summary, matching: words,
      maximumCharacters: min(1_600, max(0, characterLimit / 2)))
    if !summaryExcerpt.isEmpty { lines.append("要約: \(summaryExcerpt)") }
    lines.append(contentsOf: SummaryContentProjection.supplements(meeting.decisions, markdown: summaryExcerpt).prefix(8).map { "決定: \($0)" })
    lines.append(contentsOf: SummaryContentProjection.supplements(meeting.openQuestions, markdown: summaryExcerpt).prefix(8).map { "未決: \($0)" })

    lines += summaryFactLines(meeting, words: words, document: summaryExcerpt, budget: min(800, characterLimit / 4))

    // The transcript takes what is left after the digest, so the whole context
    // stays within the engine's budget.
    let prefix = lines.joined(separator: "\n")
    let marker = "\n文字起こし:"
    let budget = max(0, characterLimit - prefix.count - marker.count)
    let transcript = transcriptBlock(meeting, words: words, characterLimit: budget)
    if !transcript.text.isEmpty {
      lines.append("文字起こし:")
      lines.append(transcript.text)
    }

    let source = AIChatSource(
      meetingID: meeting.id,
      title: meeting.displayTitle,
      excerpts: transcript.excerpts
    )
    let joined = lines.joined(separator: "\n")
    let bounded = joined.count > characterLimit ? String(joined.prefix(characterLimit)) : joined
    return (bounded, [source])
  }

  static func summaryFactLines(_ meeting: Meeting, words: [String], document: String, budget: Int) -> [String] {
    let facts = meeting.reusableSummaryFacts.filter { fact in
      words.contains { !$0.isEmpty && fact.content.localizedCaseInsensitiveContains($0) }
    }.prefix(8)
    let supplemental = Set(SummaryContentProjection.supplements(facts.map(\.content), markdown: document))
    var used = 0
    return facts.compactMap { fact in
      let references = (fact.sourceReferences ?? []).map {
        "sourceSegmentID=" + $0.sourceSegmentID + " 引用: " + $0.quote
      }.joined(separator: " / ")
      let line = "抽出（" + fact.status.label + "、網羅性は未保証）: " + fact.content + " [" + references + "]"
      guard supplemental.contains(fact.content), used + line.count <= budget else { return nil }
      used += line.count
      return line
    }
  }

  /// A wider range: each record's digest and best spans, up to eight records and
  /// the engine's character limit.
  static func libraryContext(
    meetings: [Meeting],
    tasks: [MemoraTask],
    words: [String],
    characterLimit: Int,
    prioritizesPassages: Bool = false
  ) -> (String, [AIChatSource]) {
    guard characterLimit > 0 else { return ("", []) }
    let ranked = rank(meetings: meetings, words: words, tasks: tasks).prefix(8)
    var blocks: [String] = []
    var sources: [AIChatSource] = []
    var used = 0

    // Standalone tasks can answer a question on their own. When records also
    // match, reserve most of the space for dated, citable evidence.
    let taskBudget = ranked.isEmpty ? characterLimit : characterLimit / 5
    let looseTasks = GroundedTaskContext.render(tasks, matching: words, budget: taskBudget)
    let recordBudget = characterLimit - (looseTasks.isEmpty ? 0 : looseTasks.count + 2)

    for meeting in ranked {
      let separator = blocks.isEmpty ? 0 : 2
      let remainingBudget = recordBudget - used - separator
      guard remainingBudget > 0 else { break }
      var lines: [String] = [
        // Numbered so an answer can cite it; only these numbers become chips.
        "【資料\(sources.count + 1)】会議: \(meeting.displayTitle)",
        "日付: \(meeting.createdAt.formatted(date: .numeric, time: .omitted))"
      ]
      let summaryExcerpt = RelevantTextWindow.text(meeting.summary, matching: words,
        maximumCharacters: min(prioritizesPassages ? 1_000 : 1_200, max(0, characterLimit / 3)))
      if !summaryExcerpt.isEmpty { lines.append("要約: \(summaryExcerpt)") }
      lines.append(contentsOf: SummaryContentProjection.supplements(meeting.decisions, markdown: summaryExcerpt).prefix(5).map { "決定: \($0)" })
      lines.append(contentsOf: SummaryContentProjection.supplements(meeting.openQuestions, markdown: summaryExcerpt).prefix(5).map { "未決: \($0)" })
      lines.append(contentsOf: tasks
        .filter { $0.meetingID == meeting.id && !$0.isCompleted }
        .prefix(5)
        .map { "タスク: \($0.title)" })

      lines += summaryFactLines(meeting, words: words, document: summaryExcerpt, budget: min(500, characterLimit / 8))

      let spans = scoredSpans(of: meeting, words: words)
      let rankedSpans = spans
        .filter { $0.score > 0 }
        .sorted { $0.score > $1.score }
        .prefix(3)
      let best: [ScoredSpan]
      if prioritizesPassages {
        var available = max(0, remainingBudget - lines.joined(separator: "\n").count)
        var selected: [ScoredSpan] = []
        // Fit the strongest evidence first, then restore time order within what will actually be sent.
        for span in rankedSpans {
          let cost = span.text.count + "\n発言:\n".count
          if cost <= available { selected.append(span); available -= cost }
          else if selected.isEmpty, available > 35 {
            var clipped = span
            clipped.text = RelevantTextWindow.text(span.text, matching: words,
              maximumCharacters: available - "\n発言:\n".count)
            selected.append(clipped)
            available = 0
          }
        }
        best = selected.sorted { $0.start < $1.start }
      } else { best = rankedSpans.sorted { $0.start < $1.start } }
      var block = lines.joined(separator: "\n")
      if block.count > remainingBudget {
        guard sources.isEmpty else { continue }
        block = String(block.prefix(remainingBudget))
      }
      var excerpts: [AIChatSource.Excerpt] = []
      for span in best {
        let passage = "\n発言:\n" + span.text
        guard block.count + passage.count <= remainingBudget else { continue }
        block += passage
        excerpts.append(.init(text: snippet(span.text), start: span.start))
      }
      used += separator + block.count
      blocks.append(block)
      sources.append(
        AIChatSource(
          meetingID: meeting.id,
          title: meeting.displayTitle,
          excerpts: excerpts
        )
      )
    }

    if !looseTasks.isEmpty { blocks.append(looseTasks) }
    return (blocks.joined(separator: "\n\n"), sources)
  }

  /// The transcript as sent: whole when it fits, otherwise the high-scoring spans
  /// in time order. Also returns the excerpts shown as grounds.
  static func transcriptBlock(
    _ meeting: Meeting,
    words: [String],
    characterLimit: Int
  ) -> (text: String, excerpts: [AIChatSource.Excerpt]) {
    guard !meeting.transcript.isEmpty else { return ("", []) }

    let full = meeting.transcript
      .map { transcriptLine($0, showsSpeaker: meeting.hasSpeakerSeparation) }
      .joined(separator: "\n")
    if full.count <= characterLimit {
      return (full, topExcerpts(meeting.transcript, words: words))
    }

    let spans = scoredSpans(of: meeting, words: words)
    let scored = spans.filter { $0.score > 0 }.sorted { $0.score > $1.score }.prefix(8)
    let hasMatches = !scored.isEmpty
    let chosen = hasMatches ? Array(scored) : Array(spans.sorted { $0.start < $1.start }.prefix(3))
    let ordered = chosen.sorted { $0.start < $1.start }

    var text = ""
    var used: [ScoredSpan] = []
    for span in ordered {
      let addition = text.isEmpty ? span.text : "\n" + span.text
      if text.count + addition.count > characterLimit { break }
      text += addition
      used.append(span)
    }

    // Only matched lines are shown as grounds; an unmatched question gets none
    // rather than the transcript's opening lines presented as if they matched.
    let excerpts = hasMatches
      ? used.filter { $0.score > 0 }.prefix(3).map {
        AIChatSource.Excerpt(text: snippet($0.text), start: $0.start)
      }
      : []
    return (text, excerpts)
  }

  /// A transcript segment as one sent line, with its time (and speaker when the
  /// record separates them).
  static func transcriptLine(_ segment: TranscriptSegment, showsSpeaker: Bool) -> String {
    let stamp = MemoraFormat.duration(segment.timestamp)
    if showsSpeaker, !segment.speaker.isEmpty {
      return "[\(stamp)] \(segment.speaker): \(segment.text)"
    }
    return "[\(stamp)] \(segment.text)"
  }

  /// Transcript lines bundled into spans of about `maxLength` characters, each
  /// scored by how many of the question's terms it holds.
  static func scoredSpans(of meeting: Meeting, words: [String]) -> [ScoredSpan] {
    let showsSpeaker = meeting.hasSpeakerSeparation
    var spans: [ScoredSpan] = []
    var current: [TranscriptSegment] = []
    var length = 0

    func flush() {
      guard let first = current.first else { return }
      let text = current
        .map { transcriptLine($0, showsSpeaker: showsSpeaker) }
        .joined(separator: "\n")
      let score = words.reduce(0) { total, word in
        total + (text.localizedCaseInsensitiveContains(word) ? 1 : 0)
      }
      spans.append(ScoredSpan(start: first.timestamp, text: text, score: score))
      current = []
      length = 0
    }

    for segment in meeting.transcript {
      let lineLength = segment.text.count + 18
      if length > 0, length + lineLength > ScoredSpan.maxLength { flush() }
      current.append(segment)
      length += lineLength
    }
    flush()
    return spans
  }

  /// Up to three stored lines that match the question, in time order. When no
  /// line matches, there are no grounds to show; the opening lines are not shown
  /// as though they did.
  static func topExcerpts(
    _ transcript: [TranscriptSegment],
    words: [String]
  ) -> [AIChatSource.Excerpt] {
    guard !words.isEmpty else { return [] }
    let matched = transcript
      .map { segment -> (segment: TranscriptSegment, score: Int) in
        (segment, words.filter { segment.text.localizedCaseInsensitiveContains($0) }.count)
      }
      .filter { $0.score > 0 }
      .sorted { $0.score > $1.score }
      .prefix(3)
      .map(\.segment)
      .sorted { $0.timestamp < $1.timestamp }
    return matched.map { AIChatSource.Excerpt(text: snippet($0.text), start: $0.timestamp) }
  }

  /// A stored excerpt as shown: the sentence shortened, never rewritten.
  static func snippet(_ text: String) -> String {
    text.count > 120 ? String(text.prefix(120)) + "…" : text
  }

  /// The records worth sending, ranked by the question's terms: a title match
  /// counts most, a decision, open question or task next, and body text least.
  static func rank(meetings: [Meeting], words: [String], tasks: [MemoraTask] = []) -> [Meeting] {
    MeetingRanking.rank(meetings: meetings, words: words, tasks: tasks)
  }

  /// The text a record is searched by, without any cache, so the same result can
  /// be produced outside the model.
  static func searchableText(of meeting: Meeting) -> String {
    ([meeting.displayTitle, meeting.datedListTitle, meeting.dateTitleKey, meeting.notes, meeting.summary, meeting.summaryKnowledgeText]
      + meeting.decisions
      + meeting.openQuestions
      + meeting.keyPoints
      + meeting.transcript.map(\.text))
      .joined(separator: "\n")
  }
}
