import Foundation

/// A journal page's question range: one day, its week or its month. Kept as a
/// value so the composer, the answer sheet and its context checks agree on the
/// same period even if the visible day changes meanwhile.
struct JournalQueryPeriod: Hashable, Sendable {
  var mode: JournalMode
  var date: Date

  var subject: String {
    switch mode {
    case .day: "この日"
    case .week: "この週"
    case .month: "\(Calendar.current.component(.month, from: date))月"
    }
  }

  var placeholder: String { "\(subject)のことを聞く" }
  var scopeLabel: String { subject }

  /// The honest empty state for a question over this period.
  var emptyMessage: String {
    switch mode {
    case .day: "この日の記録はまだありません"
    case .week: "この週の記録はまだありません"
    case .month: "\(Calendar.current.component(.month, from: date))月の記録はまだありません"
    }
  }

  func interval(calendar: Calendar = .current) -> DateInterval {
    let day = calendar.startOfDay(for: date)
    switch mode {
    case .day:
      return DateInterval(start: day, end: calendar.date(byAdding: .day, value: 1, to: day) ?? day)
    case .week:
      let weekday = calendar.component(.weekday, from: day)
      let offset = (weekday - 2 + 7) % 7
      let start = calendar.date(byAdding: .day, value: -offset, to: day) ?? day
      return DateInterval(start: start, end: calendar.date(byAdding: .day, value: 7, to: start) ?? start)
    case .month:
      let parts = calendar.dateComponents([.year, .month], from: day)
      let start = calendar.date(from: parts) ?? day
      return DateInterval(start: start, end: calendar.date(byAdding: .month, value: 1, to: start) ?? start)
    }
  }

  func contains(_ value: Date, calendar: Calendar = .current) -> Bool {
    let range = interval(calendar: calendar)
    return value >= range.start && value < range.end
  }
}
