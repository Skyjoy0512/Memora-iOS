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
    var pastCount = 0
    var hasMorePast = false
    let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
    for meeting in meetings {
      let isToday = calendar.isDate(meeting.createdAt, inSameDayAs: now)
      let isYesterday = yesterday.map { calendar.isDate(meeting.createdAt, inSameDayAs: $0) } ?? false
      let isRecent = isToday || isYesterday
      let title = groupTitle(for: meeting.createdAt, now: now, calendar: calendar)
      if isRecent {
        append(meeting, to: &recent, title: title)
      } else {
        if let pastLimit, pastCount >= pastLimit {
          hasMorePast = true
          break
        }
        append(meeting, to: &past, title: title)
        pastCount += 1
      }
    }
    return Groups(recent: recent, past: past, hasMorePast: hasMorePast)
  }

  private static func append(_ meeting: Meeting, to groups: inout [HomeMinuteGroup], title: String) {
    if let index = groups.firstIndex(where: { $0.title == title }) {
      groups[index].meetings.append(meeting)
    } else {
      groups.append(HomeMinuteGroup(title: title, meetings: [meeting]))
    }
  }

  private static func groupTitle(for date: Date, now: Date, calendar: Calendar) -> String {
    let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
    if calendar.isDate(date, inSameDayAs: now) { return "今日" }
    if let yesterday, calendar.isDate(date, inSameDayAs: yesterday) { return "昨日" }
    if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) { return "今週" }
    return "それ以前"
  }
}
