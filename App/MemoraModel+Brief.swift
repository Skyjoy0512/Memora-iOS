import Foundation

// Recurring business meetings: what earlier occurrences left open, and filing
// a new recording where the last one went.
extension MemoraModel {
  /// The title with dates, numbers, brackets and spaces removed, so the
  /// occurrences of one meeting series compare equal ("週次定例 12/1" and
  /// "週次定例 12/8").
  static func seriesKey(_ title: String) -> String {
    MeetingSeriesKey.normalized(title)
  }

  /// Earlier records of the same meeting, newest first. A stored calendar series
  /// is the strongest link; without one, the occurrence identifier is used, and
  /// a title comparison only counts when the two records share a folder (or the
  /// caller has no folder context) so two unrelated meetings called 定例 are
  /// not mistaken for one series.
  func earlierRecords(seriesID: String?, eventID: String?, title: String, folderID: UUID? = nil) -> [Meeting] {
    let key = Self.seriesKey(title)
    return meetings
      .filter { meeting in
        if let seriesID, meeting.calendarSeriesID == seriesID { return true }
        if let eventID, meeting.calendarEventID == eventID { return true }
        // A generic two-character title (会議, 面談) is too common to tell
        // one series from another.
        guard key.count >= 3, Self.seriesKey(meeting.displayTitle) == key else { return false }
        guard let folderID else { return true }
        return meeting.folderIDs.contains(folderID)
      }
      .sorted { $0.createdAt > $1.createdAt }
  }

  /// What is still open going into an upcoming event, or nil when nothing
  /// earlier is known.
  func meetingBrief(for event: UpcomingMeeting, folderID: UUID? = nil,
                    seriesID: String? = nil) -> MeetingBrief? {
    let resolvedSeries = seriesID ?? CalendarService.series(forEventID: event.id)?.externalIdentifier
    let records = earlierRecords(seriesID: resolvedSeries, eventID: event.id,
                                 title: event.title, folderID: folderID)
    guard let last = records.first else { return nil }
    let recordIDs = Set(records.map(\.id))
    let openTasks = tasks
      .filter { task in !task.isCompleted && task.meetingID.map(recordIDs.contains) == true }
      .prefix(8)
    let scope = KnowledgeScope(kind: .series, identifier: "brief:" + last.id.uuidString,
                               sourceIDs: Set(records.map(\.id)), workspaceID: currentTeamID)
    let current = readableKnowledge(knowledgeItems, scope: scope, purpose: .onDeviceAI)
      .filter(\.isCurrent)
      .sorted { $0.effectiveAt > $1.effectiveAt }
    // A proposal is not a decision yet; it is offered with the changes.
    let currentDecisions = current
      .filter { $0.kind == .decision || $0.kind == .commitment }
      .filter { $0.status != .proposed }
      .prefix(4).map(\.currentValue)
    let currentOpenQuestions = current
      .filter { $0.kind == .openQuestion && $0.status == .unresolved }
      .prefix(5).map(\.currentValue)
    let recentChanges = KnowledgeContextBuilder.lines(
      items: current, events: knowledgeEvents, evidence: knowledgeEvidence,
      questionWords: [])
      .filter { $0.role == .change && $0.date > last.createdAt }
      .prefix(4)
      .map { MeetingBrief.Change(subject: $0.subject, value: $0.value,
                                 previousValue: $0.previousValue, reason: $0.reason) }
    return MeetingBrief(
      lastMeeting: last,
      recordCount: records.count,
      openTasks: Array(openTasks),
      openQuestions: Array(last.openQuestions.prefix(5)),
      decisions: Array(last.decisions.prefix(4)),
      currentDecisions: Array(currentDecisions),
      currentOpenQuestions: Array(currentOpenQuestions),
      recentChanges: Array(recentChanges)
    )
  }

  /// The folder a new recording of this event belongs in: the one its last
  /// filed occurrence of the same calendar series went to, if that folder
  /// still exists. Only the series counts here, never a title that merely
  /// looks alike, so nothing is filed into the wrong folder.
  func recurringProjectID(forEventID eventID: String) -> UUID? {
    let seriesID = CalendarService.series(forEventID: eventID)?.externalIdentifier
    return meetings
      .filter { meeting in
        if let seriesID, meeting.calendarSeriesID == seriesID { return true }
        return meeting.calendarEventID == eventID
      }
      .sorted { $0.createdAt > $1.createdAt }
      .lazy
      .compactMap(\.spaceID)
      .first { self.space(id: $0) != nil }
  }
}
