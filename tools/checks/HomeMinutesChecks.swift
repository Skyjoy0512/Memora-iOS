import Foundation

// The Home grouping reads only a record's identity and date.
struct Meeting: Identifiable {
  var id: UUID
  var createdAt: Date
}

@main
struct HomeMinutesChecks {
  static func main() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 15))!

    func meeting(minutesAgo: Int) -> Meeting {
      Meeting(id: UUID(), createdAt: now.addingTimeInterval(-Double(minutesAgo) * 60))
    }

    let today = [meeting(minutesAgo: 5), meeting(minutesAgo: 60)]
    let yesterday = [meeting(minutesAgo: 26 * 60)]
    let thisWeek = [meeting(minutesAgo: 3 * 24 * 60)]
    let older = (0..<30).map { meeting(minutesAgo: (10 + $0) * 24 * 60) }
    let all = today + yesterday + thisWeek + older

    let page = HomeMinutes.groups(all, now: now, calendar: calendar)
    precondition(page.recent.flatMap(\.meetings).count == 3, "today and yesterday were not kept together")
    precondition(page.past.flatMap(\.meetings).count == HomeMinutes.pageSize, "the history page was not bounded")
    precondition(page.hasMorePast, "a full page did not report more history")
    precondition(page.recent.first?.title == "12月11日（金）"
      && page.recent.last?.title == "12月10日（木）")
    precondition(page.past.first?.title == "12月8日（火）")
    let pageIDs = Set((page.recent + page.past).flatMap(\.meetings).map(\.id))
    precondition(pageIDs.count == 3 + HomeMinutes.pageSize, "a record appeared twice")
    precondition(page.past.last?.meetings.last?.id == older[HomeMinutes.pageSize - 2].id,
                 "the page did not follow newest-first order")

    let searched = HomeMinutes.groups(all, now: now, calendar: calendar, pastLimit: nil)
    precondition(searched.past.flatMap(\.meetings).count == 31, "a search did not look at every record")
    precondition(!searched.hasMorePast)

    let small = HomeMinutes.groups(Array(all.prefix(5)), now: now, calendar: calendar, pastLimit: 20)
    precondition(!small.hasMorePast && small.past.flatMap(\.meetings).count == 2)

    let empty = HomeMinutes.groups([], now: now, calendar: calendar)
    precondition(empty.recent.isEmpty && empty.past.isEmpty && !empty.hasMorePast)

    // A record from an earlier week keeps its own date heading.
    let earlier = HomeMinutes.groups([meeting(minutesAgo: 40 * 24 * 60)], now: now,
                                     calendar: calendar, pastLimit: nil)
    precondition(earlier.past.first?.title == "11月1日（日）")

    print("HomeMinutesChecks: passed (actual date headings, recent first, bounded history page, has-more signal, full search, empty and weekly boundaries)")
  }
}
