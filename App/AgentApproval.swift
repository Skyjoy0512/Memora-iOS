import Foundation

/// A change the agent wants to make, waiting for the person's go-ahead.
struct AgentApproval: Identifiable, Hashable {
  struct CalendarItem: Identifiable, Hashable, Sendable {
    var id = UUID()
    var title: String
    var start: Date
    var end: Date
    var location: String?
    var notes: String?
  }

  var id = UUID()
  /// The reply the request belongs to, so the card appears under it.
  var messageID: UUID
  var icon: MemoraIcon
  var title: String
  /// What exactly will change, one line per item.
  var lines: [String]
  var confirmTitle: String
  var taskDrafts: [AgentTaskDraft]?
  /// Calendar events can be reviewed as date tiles before anything is added.
  var calendarItems: [CalendarItem]? = nil
}
