import Foundation

/// The three ways one journal page can be read: a day, a week or a month.
enum JournalMode: String, CaseIterable, Hashable {
  case day
  case week
  case month

  var title: String {
    switch self {
    case .day: "日"
    case .week: "週"
    case .month: "月"
    }
  }
}
