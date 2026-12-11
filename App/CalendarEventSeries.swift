import Foundation

/// What a calendar series is called when a rule needs to describe it. Kept
/// apart from EventKit so the identity rules can be checked without a calendar.
struct CalendarEventSeries: Equatable, Sendable {
  var externalIdentifier: String
  var calendarIdentifier: String?
  var title: String
  var isRecurring: Bool
  var recurrenceSummary: String?
}
