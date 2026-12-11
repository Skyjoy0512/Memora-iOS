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
  /// False only when the person adopted a one-off event; nil on rules saved by
  /// earlier builds, which keep working.
  var isRecurring: Bool? = nil
  /// The title with dates and numbers set aside, used only to recognise the
  /// same series when its external identifier changed.
  var titleKey: String? = nil
  var isEnabled = true
  var createdAt = Date.now
  var lastFiledAt: Date? = nil
  var lastMeetingID: UUID? = nil

  func matches(seriesKey other: String) -> Bool {
    !self.seriesKey.isEmpty && self.seriesKey == other
  }

  /// What the rule would recognise if the calendar reissued its identifier.
  var fingerprint: String? {
    guard let titleKey, titleKey.count >= 3, let recurrenceSummary else { return nil }
    return [calendarIdentifier ?? "", titleKey, recurrenceSummary].joined(separator: "\u{1F}")
  }

  /// A new rule for one series. The identity is recorded from the calendar as
  /// it is at that moment.
  init(id: UUID = UUID(), folderID: UUID, series: CalendarEventSeries, title: String) {
    self.id = id
    self.folderID = folderID
    self.seriesKey = series.externalIdentifier
    self.calendarIdentifier = series.calendarIdentifier
    let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
    self.title = cleaned.isEmpty ? series.title : cleaned
    self.recurrenceSummary = series.recurrenceSummary
    self.isRecurring = series.isRecurring
    self.titleKey = MeetingSeriesKey.normalized(series.title)
  }

  init(folderID: UUID, seriesKey: String, calendarIdentifier: String?, title: String,
       recurrenceSummary: String?, isRecurring: Bool? = nil) {
    self.folderID = folderID
    self.seriesKey = seriesKey
    self.calendarIdentifier = calendarIdentifier
    self.title = title
    self.recurrenceSummary = recurrenceSummary
    self.isRecurring = isRecurring
    self.titleKey = MeetingSeriesKey.normalized(title)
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
  /// True when an earlier rule for the same calendar series exists under a
  /// changed identifier, so accepting replaces that rule instead of adding one.
  var replacesExistingRule = false
}
