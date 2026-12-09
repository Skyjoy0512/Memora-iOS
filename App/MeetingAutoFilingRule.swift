import Foundation

/// A recurring calendar meeting that Memora files into one folder without
/// asking again. The folder is a reference target only: the recording, the
/// transcript and the summary stay single records.
struct MeetingAutoFilingRule: Identifiable, Hashable, Codable {
  var id = UUID()
  var folderID: UUID
  /// EventKit's external identifier. Every occurrence of a recurring event
  /// shares it, unlike `eventIdentifier`, which is specific to one occurrence.
  var seriesKey: String
  /// The calendar the meeting was read from, kept for the rule's description.
  var calendarIdentifier: String? = nil
  /// The series title as the calendar showed it when the rule was made.
  var title: String
  var recurrenceSummary: String? = nil
  var isEnabled = true
  var createdAt = Date.now
  var lastFiledAt: Date? = nil
  var lastMeetingID: UUID? = nil

  func matches(seriesKey other: String) -> Bool {
    !self.seriesKey.isEmpty && self.seriesKey == other
  }
}

/// The optional question asked after a recorded meeting is filed into a folder:
/// keep filing this series here, or only this once.
struct AutoFilingOffer: Identifiable, Hashable {
  var id = UUID()
  var meetingID: UUID
  var folderID: UUID
  var folderName: String
  var title: String
  var seriesKey: String
  var calendarIdentifier: String?
  var recurrenceSummary: String?
}
