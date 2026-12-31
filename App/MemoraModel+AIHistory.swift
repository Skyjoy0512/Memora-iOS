import Foundation

extension MemoraModel {
  /// The exchanges so far in this chat, so a follow-up question has the thread
  /// it belongs to.
  func aiConversationContext() -> String {
    var turns: [String] = []
    var pendingQuestion: String?
    for message in aiMessages {
      if message.role == .user {
        pendingQuestion = message.text
        continue
      }
      guard !message.isThinking else { continue }
      // A failed exchange never becomes context for the next question.
      if message.failure != nil {
        pendingQuestion = nil
        continue
      }
      // Photo evidence is selected and revalidated for each question, even
      // when continuing a saved answer that used an older photo snapshot.
      guard !message.sourceCitations.contains(where: { $0.photo != nil }) else {
        pendingQuestion = nil
        continue
      }
      if let question = pendingQuestion {
        turns.append("利用者: \(question)")
      }
      turns.append("回答: \(message.text)")
      pendingQuestion = nil
    }
    return turns.suffix(6).joined(separator: "\n")
  }

  /// The records a question reaches: those whose own text contains its words,
  /// ranked by how many of them match, then by recency. A question with nothing
  /// to go on falls back to the most recent records. `allowed` is the range the
  /// question was asked over, so records outside it are never sent.
  /// The records an `AIQueryScope` allows, mirroring the chat's ranges.
  static func meetings(in scope: AIQueryScope, from meetings: [Meeting]) -> [Meeting] {
    if case .journal(let period) = scope {
      return meetings.filter { period.contains($0.createdAt) }
    }
    return meetings.filter { scope.includes(recordID: $0.id, projectID: $0.spaceID, date: $0.createdAt) }
  }

  /// Which records a scope reaches. Kept apart from the search so the scope can
  /// be checked without building a model.
  static func meetings(in scope: AIChatScope, from meetings: [Meeting]) -> [Meeting] {
    switch scope {
    case .all, .files:
      meetings
    case .projects:
      meetings.filter { $0.spaceID != nil }
    }
  }

  /// The tasks whose record is within the allowed set.
  static func tasks(in allowedMeetings: [Meeting], from tasks: [MemoraTask]) -> [MemoraTask] {
    let allowedIDs = Set(allowedMeetings.map(\.id))
    return tasks.filter { task in
      guard let meetingID = task.meetingID else { return false }
      return allowedIDs.contains(meetingID)
    }
  }

  /// The tasks a scope reaches: a project scope never sees tasks from records
  /// that are not in a project.
  static func openTasks(in scope: AIChatScope, from tasks: [MemoraTask], meetings: [Meeting]) -> [MemoraTask] {
    let open = tasks.filter { !$0.isCompleted }
    switch scope {
    case .all:
      return open
    case .files:
      return open.filter { task in
        guard let meetingID = task.meetingID else { return false }
        return meetings.contains { $0.id == meetingID }
      }
    case .projects:
      let projectMeetingIDs = Set(Self.meetings(in: .projects, from: meetings).map(\.id))
      return open.filter { task in
        guard let meetingID = task.meetingID else { return false }
        return projectMeetingIDs.contains(meetingID)
      }
    }
  }

  /// Terms that carry no meaning on their own, so matching on them would rank
  /// records at random.
  static let questionStopWords: Set<String> = [
    "こと", "です", "ます", "した", "する", "ある", "いる", "について", "なに", "どう",
    "何", "誰", "どこ", "いつ", "これ", "それ", "あれ", "から", "まで", "より", "ので",
    "けど", "って", "には", "では", "とは", "たい", "ない"
  ]

  /// The terms worth matching a question on. Punctuation is dropped, and a run
  /// of Japanese is cut into two-character pieces, so 「会議の決定は？」 can still
  /// reach records that talk about 会議 and 決定. A two-character run of kana
  /// alone is a grammatical particle, not a term, so it is left out.
  /// The Japanese letters a question can be made of. Built from scalar ranges,
  /// not a literal string, so the whole blocks are covered.
  static let japaneseLetters: CharacterSet = {
    var set = CharacterSet()
    for value in 0x3041...0x309F { set.insert(Unicode.Scalar(value)!) } // hiragana
    for value in 0x30A0...0x30FF { set.insert(Unicode.Scalar(value)!) } // katakana
    for value in 0x4E00...0x9FFF { set.insert(Unicode.Scalar(value)!) } // CJK
    set.insert(Unicode.Scalar(0x3005)!) // 々
    return set
  }()

  static func questionWords(in question: String) -> [String] {
    let letters = CharacterSet.alphanumerics.union(japaneseLetters)

    var terms: Set<String> = []
    for token in question.components(separatedBy: letters.inverted) where !token.isEmpty {
      if token.allSatisfy(\.isASCII) {
        if token.count >= 2 {
          terms.insert(token)
        }
        continue
      }
      guard token.count >= 2 else { continue }
      if isWorthKeeping(token) {
        terms.insert(token)
      }
      let characters = Array(token)
      for index in 0..<(characters.count - 1) {
        let piece = String(characters[index...index + 1])
        if isWorthKeeping(piece) {
          terms.insert(piece)
        }
      }
    }
    return Array(terms)
  }

  /// A term is worth keeping unless it is a stop word or a two-character run of
  /// kana, which is almost always a particle.
  static func isWorthKeeping(_ term: String) -> Bool {
    guard !questionStopWords.contains(term) else { return false }
    if term.count == 2, term.allSatisfy(isHiragana) {
      return false
    }
    return true
  }

  static func isHiragana(_ character: Character) -> Bool {
    guard let scalar = character.unicodeScalars.first else { return false }
    return (0x3041...0x309F).contains(scalar.value)
  }

  func saveAIExchange(
    question: String,
    answer: String,
    scopeLabel: String,
    engineLabel: String,
    modelLabel: String?,
    cloudProvenance: AIConversationProvenance? = nil,
    webResearchReportID: UUID? = nil,
    sourceCitations: [ProjectCitation]? = nil,
    attachmentCitations: [AIAttachmentCitation]? = nil,
    attachment: AIAttachment? = nil,
    recordFeedback: Bool = true
  ) {
    let entryID = UUID()
    let candidate = aiMessages.last(where: { $0.role == .assistant })
    let last = candidate?.text == answer ? candidate : nil
    let userFile = attachment ?? aiMessages.last(where: { $0.role == .user && $0.text == question })?.attachment
    let citations = sourceCitations ?? last?.sourceCitations ?? []
    let clips = Array((attachmentCitations ?? last?.attachmentCitations ?? []).filter(\.isValid).prefix(64))
    let references = (last?.sources ?? []).compactMap { recordReference(for: .meeting($0.meetingID)) }
    // Local retrieval can use this metadata, but history saved after a local
    // answer cannot authorize replay of the context it may have inherited.
    var provenance = cloudProvenance ?? (last?.isAgentReply == false
      ? AIConversationProvenance(references: references, workspaceID: currentTeamID,
        memoryFingerprint: cloudMemoryFingerprint) : nil)
    if !citations.isEmpty || !clips.isEmpty || userFile != nil { provenance?.isComplete = false }
    let episode = isAIMemoryEnabled ? AIEpisode(id: entryID, sessionID: aiConversationID, date: .now,
      topic: String(question.prefix(120)), objective: String(question.prefix(240)), summary: String(answer.prefix(600)),
      personIDs: aiPersonScopeID.map { [$0] } ?? [], recordIDs: (last?.sources ?? []).map(\.meetingID),
      documentIDs: last?.documentIDs ?? [], sourceMessageIDs: last.map { [$0.id] } ?? [], workspaceID: currentTeamID,
      provenance: provenance) : nil
    aiHistory.insert(
      AIConversationEntry(
        id: entryID,
        question: question,
        answer: answer,
        scopeLabel: scopeLabel,
        engineLabel: engineLabel,
        modelLabel: modelLabel,
        createdAt: .now,
        cloudProvenance: provenance,
        webResearchReportID: webResearchReportID,
        episode: episode, sourceCitations: citations.isEmpty ? nil : citations,
        attachmentCitations: clips.isEmpty ? nil : clips, attachment: userFile.flatMap(AIAttachmentFileReference.init),
        sourceMessageID: last?.id, generatedUI: last?.generatedUI,
        wasStopped: last?.wasStopped == true ? true : nil
      ),
      at: 0
    )
    persistAIHistory()
    if recordFeedback { InteractionFeedback.shared.send(.success) }
  }

  func deleteAIHistoryEntry(_ id: UUID) {
    guard let index = aiHistory.firstIndex(where: { $0.id == id }) else { return }
    let removed = aiHistory[index]
    let candidate = aiHistory.filter { $0.id != id }
    guard !isRestoring, persistNow(candidate, forKey: StorageKey.aiHistory) else { return }
    aiHistory = candidate
    scheduleUndo(UndoAction(message: "「\(removed.question)」の会話を削除しました") { [weak self] in
      guard let self, !self.isRestoring, !self.aiHistory.contains(where: { $0.id == id }) else { return false }
      var restored = self.aiHistory
      restored.insert(removed, at: min(index, restored.count))
      guard self.persistNow(restored, forKey: StorageKey.aiHistory) else { return false }
      self.aiHistory = restored
      return true
    } finalize: {})
  }
}
