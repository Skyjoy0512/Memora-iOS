import Foundation

extension MemoraModel {
  /// Puts one corrected word right in the chosen lines of a note, in one save.
  func correctTranscriptWord(_ change: TranscriptWordChange, in meetingID: UUID,
                             segmentIDs: Set<UUID>, remembers: Bool) async -> Bool {
    if !segmentIDs.isEmpty {
      let stored = await commitMeetingChange(meetingID) { meeting in
        for index in meeting.transcript.indices where segmentIDs.contains(meeting.transcript[index].id) {
          meeting.transcript[index].text = TranscriptCorrections.replacing(
            change.heard, with: change.correct, in: meeting.transcript[index].text)
        }
        meeting.updatedAt = .now
      }
      guard stored else { return false }
      knowledgeSourceChanged(meetingID: meetingID)
    }
    if remembers {
      addGlossaryTerm(change.correct)
      // Kept under the glossary term, so removing the term stops the correction.
      if let term = glossaryTerms.first(where: { $0.caseInsensitiveCompare(change.correct) == .orderedSame }) {
        TranscriptCorrections.remember(.init(heard: change.heard, correct: term))
      }
    }
    return true
  }

  /// What recognition returned, with the person's own words put right.
  func correctedTranscript(_ segments: [TranscriptSegment]) -> [TranscriptSegment] {
    let pairs = TranscriptCorrections.stored()
    let words = glossaryTerms
    guard !pairs.isEmpty || !words.isEmpty else { return segments }
    return segments.map { segment in
      var segment = segment
      segment.text = TranscriptCorrections.apply(segment.text, pairs: pairs, glossary: words)
      return segment
    }
  }

  // MARK: - 「これは終わりましたか？」

  private static let followUpKey = "memora.tasks.followUpAnswered"

  /// Open tasks from earlier notes of the same meeting that came up again here.
  func taskFollowUps(in meetingID: UUID) -> [TaskFollowUp] {
    guard currentTeamID == nil, let record = meeting(id: meetingID), record.status == .ready else { return [] }
    let earlier = Set(earlierRecords(of: record).map(\.id))
    guard !earlier.isEmpty else { return [] }
    let open = tasks.filter { !$0.isCompleted && $0.meetingID.map(earlier.contains) == true }
    let answered = Set((UserDefaults.standard.stringArray(forKey: Self.followUpKey) ?? [])
      .filter { $0.hasPrefix(meetingID.uuidString) }
      .compactMap { UUID(uuidString: String($0.dropFirst(meetingID.uuidString.count + 1))) })
    return TaskFollowUp.find(tasks: open.map { ($0.id, $0.title) }, in: record.transcript, answered: answered)
  }

  func answerTaskFollowUp(_ followUp: TaskFollowUp, in meetingID: UUID, isDone: Bool) {
    if isDone, let task = task(id: followUp.taskID), !task.isCompleted { toggleTask(task.id) }
    var answers = UserDefaults.standard.stringArray(forKey: Self.followUpKey) ?? []
    answers.append("\(meetingID.uuidString)|\(followUp.taskID.uuidString)")
    UserDefaults.standard.set(Array(answers.suffix(500)), forKey: Self.followUpKey)
  }
}
