import Foundation

/// A recurring calendar series, before a folder adopts it as an auto-filing
/// rule. The external identifier is what makes the rule survive new
/// occurrences; the title alone is never used as identity.
struct UpcomingCalendarSeries: Identifiable, Equatable {
  var id: String
  var title: String
  var nextStart: Date
  var recurrenceSummary: String?
  var calendarIdentifier: String?
  var externalIdentifier: String
}
