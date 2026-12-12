import Foundation

/// Everything the records say about one person: the meetings they were in or
/// spoke in, what they took on, what was decided with them, and where the
/// journal mentions them. Built from the records, nothing inferred.
struct PersonMemory {
  struct Decision: Hashable {
    var meetingID: UUID
    var meetingTitle: String
    var date: Date
    var text: String
  }

  /// A decision or open question from a meeting this person attended. It is
  /// evidence of participation, not of what the person said or agreed to.
  struct KnowledgeLine: Hashable, Identifiable {
    var id: UUID
    /// Already localised, so this view value does not depend on the knowledge
    /// enums and can be built by any caller.
    var kindLabel: String
    var subject: String
    var value: String
    var statusLabel: String
    var isProposal: Bool
    var isUnresolved: Bool
    var date: Date
    var meetingID: UUID?
    var audioStartTime: TimeInterval?
  }

  /// A transcript line whose speaker is known to be this person. An uncertain
  /// speaker name is not attributed.
  struct Statement: Hashable, Identifiable {
    var id: UUID { meetingID }
    var meetingID: UUID
    var meetingTitle: String
    var date: Date
    var text: String
    var start: TimeInterval
  }

  var person: Person
  /// Newest first.
  var meetings: [Meeting]
  /// A selected assignee is evidence of assignment, not proof of a spoken promise.
  var assignedTasks: [MemoraTask]
  /// Open tasks from meetings with them that are assigned to someone else or
  /// no one: what is still owed between you.
  var sharedTasks: [MemoraTask]
  /// Newest first, a few per meeting.
  var decisions: [Decision]
  var journalEntries: [LifeLogEntry]
  var nameMatchedTasks: [MemoraTask] = []
  var nameMatchedJournalEntries: [LifeLogEntry] = []
  /// Current knowledge from meetings they attended, newest first.
  var knowledge: [KnowledgeLine] = []
  /// Their own lines, only where the speaker is certain.
  var statements: [Statement] = []

  var conversationSummary: PersonConversationSummary {
    PersonConversationSummary(topics: meetings.prefix(30).map { meeting in
      .init(id: meeting.id, title: meeting.displayTitle, date: meeting.createdAt,
        summary: String(meeting.summaryPreview.prefix(500)), decisions: meeting.decisions, unresolved: meeting.openQuestions)
    })
  }

  var lastMet: Date? {
    meetings.first?.createdAt
  }
}
