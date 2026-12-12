import Foundation

/// What is still open from earlier meetings of the same series, gathered
/// before the next one starts. Built from the records alone, no model.
struct MeetingBrief {
  /// The latest earlier record of this meeting.
  var lastMeeting: Meeting
  /// How many earlier records were found in all.
  var recordCount: Int
  /// Unfinished tasks from those records.
  var openTasks: [MemoraTask]
  /// What the last meeting left undecided.
  var openQuestions: [String]
  /// What the last meeting decided.
  var decisions: [String]
  /// Decisions the knowledge layer still holds as current for this series.
  var currentDecisions: [String] = []
  /// Questions the layer still holds as unresolved for this series.
  var currentOpenQuestions: [String] = []
  /// Knowledge that moved since the last record of this series.
  var recentChanges: [Change] = []

  struct Change: Equatable {
    var subject: String
    var value: String
    var previousValue: String?
    var reason: String?
  }

  var isEmpty: Bool {
    openTasks.isEmpty && openQuestions.isEmpty && decisions.isEmpty
      && currentDecisions.isEmpty && currentOpenQuestions.isEmpty && recentChanges.isEmpty
  }
}
