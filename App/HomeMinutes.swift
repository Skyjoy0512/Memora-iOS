import Foundation

/// One date heading on Home.
struct HomeMinuteGroup: Identifiable {
  var id: String { title }
  var title: String
  var meetings: [Meeting]
}

/// Home's history page: today and yesterday first, then a bounded number of
/// older records. Grouping is done once per render and stops as soon as the
/// page is full, so a large archive does not cost a full scan on every update.
/// A search passes no limit and still looks at every record.
enum HomeMinutes {
  static let pageSize = 20

  struct Groups {
    var recent: [HomeMinuteGroup]
    var past: [HomeMinuteGroup]
    var hasMorePast: Bool
  }

  static func groups(_ meetings: [Meeting], now: Date = .now,
                     calendar: Calendar = .current, pastLimit: Int? = pageSize) -> Groups {
    var recent: [HomeMinuteGroup] = []
    var past: [HomeMinuteGroup] = []
    var recentIndex: [String: Int] = [:]
    var pastIndex: [String: Int] = [:]
    var pastCount = 0
    var hasMorePast = false
    let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
    var titleCache: [Date: String] = [:]
    for meeting in meetings {
      let isToday = calendar.isDate(meeting.createdAt, inSameDayAs: now)
      let isYesterday = yesterday.map { calendar.isDate(meeting.createdAt, inSameDayAs: $0) } ?? false
      let isRecent = isToday || isYesterday
      let day = calendar.startOfDay(for: meeting.createdAt)
      let title: String
      if let cached = titleCache[day] {
        title = cached
      } else {
        title = groupTitle(for: meeting.createdAt, calendar: calendar)
        titleCache[day] = title
      }
      if isRecent {
        append(meeting, to: &recent, index: &recentIndex, title: title)
      } else {
        if let pastLimit, pastCount >= pastLimit {
          hasMorePast = true
          break
        }
        append(meeting, to: &past, index: &pastIndex, title: title)
        pastCount += 1
      }
    }
    return Groups(recent: recent, past: past, hasMorePast: hasMorePast)
  }

  private static func append(_ meeting: Meeting, to groups: inout [HomeMinuteGroup],
                             index: inout [String: Int], title: String) {
    if let position = index[title] {
      groups[position].meetings.append(meeting)
    } else {
      index[title] = groups.count
      groups.append(HomeMinuteGroup(title: title, meetings: [meeting]))
    }
  }

  /// Home uses the actual meeting date, matching the Figma's date headings,
  /// instead of relative labels such as 今日/昨日. Calendar components avoid a
  /// DateFormatter allocation for every row in a large search result.
  private static func groupTitle(for date: Date, calendar: Calendar) -> String {
    let components = calendar.dateComponents([.month, .day, .weekday], from: date)
    let weekday = components.weekday.map { weekdayNames[($0 - 1) % weekdayNames.count] } ?? ""
    return "\(components.month ?? 0)月\(components.day ?? 0)日（\(weekday)）"
  }

  private static let weekdayNames = ["日", "月", "火", "水", "木", "金", "土"]
}
