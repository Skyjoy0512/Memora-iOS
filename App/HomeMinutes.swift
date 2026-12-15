import Foundation

/// One date heading on Home. The identity is the calendar day itself, not the
/// display title: the same month/day recurs every year, and grouping by the
/// title would merge two different years into one section.
struct HomeMinuteGroup: Identifiable {
  var id: Date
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
    var recentIndex: [Date: Int] = [:]
    var pastIndex: [Date: Int] = [:]
    var pastCount = 0
    var hasMorePast = false
    let today = calendar.startOfDay(for: now)
    let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
    let currentYear = calendar.component(.year, from: now)
    var titleCache: [Date: String] = [:]
    for meeting in meetings {
      let day = calendar.startOfDay(for: meeting.createdAt)
      let isRecent = day == today || day == yesterday
      let title: String
      if let cached = titleCache[day] {
        title = cached
      } else {
        let year = calendar.component(.year, from: day)
        title = groupTitle(for: day, includesYear: year != currentYear, calendar: calendar)
        titleCache[day] = title
      }
      if isRecent {
        append(meeting, day: day, to: &recent, index: &recentIndex, title: title)
      } else {
        if let pastLimit, pastCount >= pastLimit {
          hasMorePast = true
          break
        }
        append(meeting, day: day, to: &past, index: &pastIndex, title: title)
        pastCount += 1
      }
    }
    return Groups(recent: recent, past: past, hasMorePast: hasMorePast)
  }

  private static func append(_ meeting: Meeting, day: Date, to groups: inout [HomeMinuteGroup],
                             index: inout [Date: Int], title: String) {
    if let position = index[day] {
      groups[position].meetings.append(meeting)
    } else {
      index[day] = groups.count
      groups.append(HomeMinuteGroup(id: day, title: title, meetings: [meeting]))
    }
  }

  /// Home uses the actual meeting date, matching the Figma's date headings,
  /// instead of relative labels such as 今日/昨日. Dates outside the current
  /// year include the year so archives cannot look like duplicate days.
  /// Calendar components avoid a DateFormatter allocation per row.
  private static func groupTitle(for date: Date, includesYear: Bool, calendar: Calendar) -> String {
    let components = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
    let weekday = components.weekday.map { weekdayNames[($0 - 1) % weekdayNames.count] } ?? ""
    let yearPrefix = includesYear ? "\(components.year ?? 0)年" : ""
    return "\(yearPrefix)\(components.month ?? 0)月\(components.day ?? 0)日（\(weekday)）"
  }

  private static let weekdayNames = ["日", "月", "火", "水", "木", "金", "土"]
}
