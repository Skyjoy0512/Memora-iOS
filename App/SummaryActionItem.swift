import Foundation

/// One next step found in a meeting. Owner and due are kept as the meeting
/// said them; nil means the meeting did not say, never a guess.
struct SummaryActionItem: Hashable, Codable {
  var title: String
  var detail: String = ""
  var owner: String?
  var due: String?
  /// The lines where someone took it on, or was asked to.
  var sourceSegmentIDs: [String]?

  /// The words the engines use for "not said". Treated as no value, so a task
  /// never gets "未定" as its assignee.
  static let unknownMarkers: Set<String> = [
    "", "-", "—", "未定", "未指定", "不明", "なし", "記載なし", "期日未記載", "未記載", "tbd", "unknown", "n/a"
  ]

  /// How two titles are compared: case, width and spacing do not matter.
  static func titleKey(_ title: String) -> String {
    let half = title.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? title
    return half.lowercased().filter { !$0.isWhitespace }
  }

  /// Nil for anything that means "not said", with a leading @ removed.
  static func normalized(_ value: String?) -> String? {
    guard var value = value?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
    if value.hasPrefix("@") || value.hasPrefix("＠") { value.removeFirst() }
    value = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return unknownMarkers.contains(value.lowercased()) ? nil : value
  }

  /// The due date, only when the meeting named a calendar date. Relative words
  /// such as 来週 are left alone rather than turned into a guessed day.
  func dueDate(relativeTo meetingDate: Date, calendar: Calendar = .current) -> Date? {
    guard let due = Self.normalized(due) else { return nil }
    let digits = due.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? due

    if let match = digits.firstMatch(of: #/(\d{4})[-\/年](\d{1,2})[-\/月](\d{1,2})/#) {
      return calendar.date(from: DateComponents(
        year: Int(match.1), month: Int(match.2), day: Int(match.3)
      ))
    }
    if let match = digits.firstMatch(of: #/(\d{1,2})[\/月](\d{1,2})日?/#) {
      let meetingYear = calendar.component(.year, from: meetingDate)
      guard var date = calendar.date(from: DateComponents(
        year: meetingYear, month: Int(match.1), day: Int(match.2)
      )) else { return nil }
      // A month already well behind the meeting means the next year's date.
      if date < meetingDate.addingTimeInterval(-60 * 24 * 60 * 60),
         let next = calendar.date(byAdding: .year, value: 1, to: date) {
        date = next
      }
      return date
    }
    return nil
  }

  /// A deterministic candidate derived from the meeting date for relative
  /// wording. This is only offered; the due date stays unset until a tap.
  /// Ambiguous or recurring wording stays unset rather than guessing a day.
  func suggestedDueDate(relativeTo meetingDate: Date, calendar: Calendar = .current) -> Date? {
    guard let phrase = Self.normalized(due), dueDate(relativeTo: meetingDate, calendar: calendar) == nil else { return nil }
    let normalized = (phrase.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? phrase)
      .replacingOccurrences(of: " ", with: "")
      .replacingOccurrences(of: "　", with: "")
    guard !normalized.isEmpty, !normalized.contains(where: { $0.isNumber }) else { return nil }
    let lower = normalized.lowercased()
    let rejected = ["先週", "先月", "去年", "昨日", "きのう", "毎週", "毎日", "毎月",
      "以降", "以前", "以外", "まで", "から", "頃", "ごろ", "前後", "目安",
      "なるべく", "できれば", "可能なら", "遅くとも", "早め", "未定", "tbd", "祝", "休日"]
    if rejected.contains(where: { lower.contains($0) }) { return nil }
    let day = calendar.startOfDay(for: meetingDate)
    if normalized == "今日" || normalized == "本日" { return day }
    if normalized == "明日" || normalized == "あした" || normalized == "あす" {
      return calendar.date(byAdding: .day, value: 1, to: day)
    }
    if normalized == "明後日" || normalized == "あさって" {
      return calendar.date(byAdding: .day, value: 2, to: day)
    }
    let weekdayNames = ["月": 2, "火": 3, "水": 4, "木": 5, "金": 6, "土": 7, "日": 1]
    let weekdayMatches = normalized.matches(of: #/([月火水木金土日])曜/#)
    guard weekdayMatches.count == 1,
          let targetWeekday = weekdayNames[String(weekdayMatches[0].1)] else { return nil }
    // 再来週 contains 来週 as a substring, so check it first and reject mixes.
    let hasTwoWeeks = normalized.contains("再来週")
    let remainder = normalized.replacingOccurrences(of: "再来週", with: "")
    let hasOneWeek = remainder.contains("来週") || remainder.contains("翌週")
    let hasThisWeek = remainder.contains("今週")
    if hasTwoWeeks && (hasOneWeek || hasThisWeek) { return nil }
    if hasOneWeek && hasThisWeek { return nil }
    var mondayCalendar = calendar
    mondayCalendar.firstWeekday = 2
    guard let weekStart = mondayCalendar.dateInterval(of: .weekOfYear, for: day)?.start else { return nil }
    let offset = targetWeekday == 1 ? 6 : targetWeekday - 2
    var candidate = mondayCalendar.startOfDay(for: weekStart)
    candidate = mondayCalendar.date(byAdding: .day, value: offset, to: candidate) ?? candidate
    if hasTwoWeeks { return mondayCalendar.date(byAdding: .day, value: 14, to: candidate) }
    if hasOneWeek { return mondayCalendar.date(byAdding: .day, value: 7, to: candidate) }
    if hasThisWeek { return candidate >= day ? candidate : nil }
    if candidate < day {
      candidate = mondayCalendar.date(byAdding: .day, value: 7, to: candidate) ?? candidate
    }
    return candidate
  }
}
