import Foundation

/// How a recurring calendar meeting is recognised across occurrences.
///
/// `externalIdentifier` alone is not enough: EventKit can hand out a new one
/// after the series is edited or the calendar is re-synced, and two calendars
/// can briefly report the same identifier. A rule therefore also remembers the
/// calendar it came from and a title key with dates and numbers set aside, and
/// an identifier that changed is only ever a candidate for confirmation.
struct MeetingSeriesIdentity: Equatable, Sendable {
  var externalIdentifier: String
  var calendarIdentifier: String?
  var titleKey: String
  var recurrenceSummary: String?
  var isRecurring: Bool

  init(externalIdentifier: String, calendarIdentifier: String?, title: String,
       recurrenceSummary: String?, isRecurring: Bool) {
    self.externalIdentifier = externalIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
    let calendar = calendarIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
    self.calendarIdentifier = calendar?.isEmpty == false ? calendar : nil
    self.titleKey = MeetingSeriesKey.normalized(title)
    self.recurrenceSummary = recurrenceSummary
    self.isRecurring = isRecurring
  }

  /// What remains stable when only the identifier changed. The title is only
  /// used together with the calendar and the recurrence, never alone.
  var fingerprint: String? {
    guard !titleKey.isEmpty, titleKey.count >= 3, let recurrenceSummary else { return nil }
    return [calendarIdentifier ?? "", titleKey, recurrenceSummary].joined(separator: "\u{1F}")
  }
}

enum MeetingSeriesKey {
  /// A title with dates, numbers, brackets and spaces removed, so the
  /// occurrences of one meeting series compare equal ("週次定例 12/1" and
  /// "週次定例 12/8"). A generic two-character title stays too short to use as
  /// identity on its own.
  static func normalized(_ title: String) -> String {
    let ignored = CharacterSet.decimalDigits
      .union(.whitespacesAndNewlines)
      .union(.punctuationCharacters)
      .union(.symbols)
      .union(CharacterSet(charactersIn: "第回月日年（）【】「」"))
    return String(String.UnicodeScalarView(title.lowercased().unicodeScalars.filter { !ignored.contains($0) }))
  }
}

/// The answer to "which rule, if any, owns this recording?".
enum MeetingSeriesMatch: Equatable {
  case exact(MeetingAutoFilingRule)
  /// More than one rule claims this series, or the calendar cannot tell them
  /// apart. Nothing is filed until the person decides.
  case ambiguous
  /// The calendar series looks like this rule, but its identifier changed.
  /// The rule is a candidate for confirmation, not an automatic destination.
  case changedIdentity(MeetingAutoFilingRule)
  case none

  var rule: MeetingAutoFilingRule? {
    switch self {
    case .exact(let rule), .changedIdentity(let rule): rule
    case .ambiguous, .none: nil
    }
  }
}

enum MeetingSeriesResolver {
  static func resolve(_ series: MeetingSeriesIdentity, in rules: [MeetingAutoFilingRule]) -> MeetingSeriesMatch {
    guard !series.externalIdentifier.isEmpty else { return .none }

    let sameIdentifier = rules.filter { $0.matches(seriesKey: series.externalIdentifier) }
    // A rule recorded for another calendar never claims this identifier.
    let usable = sameIdentifier.filter { rule in
      guard let known = rule.calendarIdentifier, let current = series.calendarIdentifier else { return true }
      return known == current
    }
    if usable.count > 1 {
      let folders = Set(usable.map(\.folderID))
      return folders.count == 1 ? .exact(usable[0]) : .ambiguous
    }
    if let rule = usable.first {
      // A second rule on a different calendar with the same identifier makes
      // the identifier itself untrustworthy.
      return sameIdentifier.count > 1 ? .ambiguous : .exact(rule)
    }
    guard let fingerprint = series.fingerprint else { return .none }
    let changed = rules.filter { $0.fingerprint == fingerprint && !$0.matches(seriesKey: series.externalIdentifier) }
    if changed.count == 1, let rule = changed.first {
      return .changedIdentity(rule)
    }
    if changed.count > 1 { return .ambiguous }
    return .none
  }
}
