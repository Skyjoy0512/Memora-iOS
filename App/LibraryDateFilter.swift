import Foundation

/// Narrows a Library search to a window of time. The folder tree and Home keep
/// their own scopes; this only filters the files a query returns.
enum LibraryDateFilter: String, CaseIterable, Identifiable {
  case all
  case today
  case week
  case month

  var id: Self { self }

  var title: String {
    switch self {
    case .all: "すべて"
    case .today: "今日"
    case .week: "今週"
    case .month: "今月"
    }
  }

  func includes(_ date: Date, calendar: Calendar = .current) -> Bool {
    switch self {
    case .all:
      true
    case .today:
      calendar.isDateInToday(date)
    case .week:
      calendar.isDate(date, equalTo: .now, toGranularity: .weekOfYear)
    case .month:
      calendar.isDate(date, equalTo: .now, toGranularity: .month)
    }
  }
}
