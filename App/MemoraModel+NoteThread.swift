import Foundation

/// Notes that belong together: the same calendar series, the same title in the
/// same folder, or a link found from what was said.
extension MemoraModel {
  /// Every note of the same meeting as this one, newest first, itself included.
  func noteThread(of id: UUID) -> [Meeting] {
    guard let start = meeting(id: id) else { return [] }
    var found: [UUID: Meeting] = [id: start]
    var waiting = [start]
    let later = Dictionary(grouping: meetings.filter { $0.continuesMeetingID != nil }, by: \.continuesMeetingID)
    // The occurrences of one series all ask the same question, so ask it once.
    var asked = Set<String>()
    while let record = waiting.popLast(), found.count < 60 {
      let refused = Set(record.refusedContinuationIDs ?? [])
      var next: [Meeting] = []
      let place = record.folderIDs.first?.uuidString ?? ""
      if asked.insert([record.calendarSeriesID ?? record.calendarEventID ?? "", Self.seriesKey(record.displayTitle), place]
        .joined(separator: "|")).inserted {
        next = earlierRecords(seriesID: record.calendarSeriesID, eventID: record.calendarEventID,
                              title: record.displayTitle, folderID: record.folderIDs.first)
      }
      if let earlier = record.continuesMeetingID.flatMap({ meeting(id: $0) }) { next.append(earlier) }
      next += later[record.id] ?? []
      for other in next where found[other.id] == nil && !refused.contains(other.id)
        && other.refusedContinuationIDs?.contains(record.id) != true {
        found[other.id] = other
        waiting.append(other)
      }
    }
    return found.values.sorted { $0.createdAt > $1.createdAt }
  }

  /// The notes before this one in the same meeting, newest first.
  func earlierRecords(of record: Meeting) -> [Meeting] {
    noteThread(of: record.id).filter { $0.id != record.id && $0.createdAt < record.createdAt }
  }

  /// Subjects this summary may name again. A note that may not leave the phone
  /// gives none, and neither does one with narrower permissions than this one.
  func earlierTopics(for record: Meeting, usesCloud: Bool) -> [String] {
    var seen = Set<String>()
    return earlierRecords(of: record).prefix(6)
      .filter { !Self.opens(record.effectivePrivacy, beyond: $0.effectivePrivacy) }
      .filter { !usesCloud || RecordAccessPolicy.allows($0.effectivePrivacy, purpose: .cloudAI) }
      .flatMap { ($0.activeSummaryVersion?.presentation?.views ?? []).compactMap(\.topic) }
      .filter { seen.insert(NoteContinuation.key($0)).inserted }
  }

  /// The one earlier note worth asking about, or nil.
  func continuationToAsk(for id: UUID) -> Meeting? {
    guard let record = meeting(id: id), record.continuesMeetingID == nil, earlierRecords(of: record).isEmpty,
          case .ask(let earlier) = continuationAnswer(for: record) else { return nil }
    return meeting(id: earlier)
  }

  /// Called when a summary is ready. Links only what is clear.
  func linkContinuation(of id: UUID) {
    guard currentTeamID == nil, !isRestoring, isStoreWritable(), let record = meeting(id: id),
          record.continuesMeetingID == nil, earlierRecords(of: record).isEmpty,
          case .link(let earlier) = continuationAnswer(for: record) else { return }
    updateMeeting(id) { $0.continuesMeetingID = earlier }
  }

  /// The person's own answer. It moves no folder and changes no sharing.
  @discardableResult
  func answerContinuation(of id: UUID, from earlierID: UUID, isSame: Bool) -> Bool {
    updateMeeting(id) { record in
      if isSame {
        record.continuesMeetingID = earlierID
        record.refusedContinuationIDs?.removeAll { $0 == earlierID }
      } else {
        if record.continuesMeetingID == earlierID { record.continuesMeetingID = nil }
        var refused = record.refusedContinuationIDs ?? []
        if !refused.contains(earlierID) { refused.append(earlierID) }
        record.refusedContinuationIDs = refused
      }
    }
  }

  private func continuationAnswer(for record: Meeting) -> NoteContinuation.Answer {
    let limit = record.createdAt.addingTimeInterval(-NoteContinuation.window)
    let earlier = meetings.filter { $0.createdAt < record.createdAt && $0.createdAt >= limit && !SampleContent.isSample(meetingID: $0.id) }
    return NoteContinuation.answer(for: continuationNote(record), among: earlier.map(continuationNote))
  }

  private func continuationNote(_ record: Meeting) -> NoteContinuation.Note {
    let own = Set(ownerNames + ["自分", "私"])
    let spoken = record.transcript.lazy.filter(\.speakerIsCertain).map(\.speaker)
      .filter { !SpeakerNameReplacement.isGenerated($0) }
    let people = Set(participants(in: record.id).map(\.name)).union(spoken).subtracting(own)
    let topics = (record.activeSummaryVersion?.presentation?.views ?? []).compactMap(\.topic)
      + (record.activeSummaryVersion?.knowledge?.topics.map(\.title) ?? [])
    var seen = Set<String>()
    return NoteContinuation.Note(id: record.id, date: record.createdAt, titleKey: Self.seriesKey(record.displayTitle),
      people: people, topics: topics.filter { seen.insert(NoteContinuation.key($0)).inserted },
      refused: Set(record.refusedContinuationIDs ?? []))
  }
}
