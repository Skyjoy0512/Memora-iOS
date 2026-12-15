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

    // Same month/day/weekday in different years are distinct days, not one group.
    let laterNow = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 15))!
    let currentYearDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 10))!
    let olderYearDate = calendar.date(from: DateComponents(year: 2015, month: 12, day: 11, hour: 10))!
    let repeated = HomeMinutes.groups(
      [Meeting(id: UUID(), createdAt: currentYearDate), Meeting(id: UUID(), createdAt: olderYearDate)],
      now: laterNow, calendar: calendar, pastLimit: nil)
    precondition(repeated.past.count == 2, "same month/day in different years merged")
    precondition(repeated.past[0].title == "12月11日（金）")
    precondition(repeated.past[1].title == "2015年12月11日（金）")
    precondition(repeated.past[0].id != repeated.past[1].id)
    precondition(repeated.past[0].meetings.count == 1 && repeated.past[1].meetings.count == 1)

    // Year boundary: today/yesterday stay recent, and an older year is labelled.
    let newYearNow = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 0, minute: 30))!
    let newYearToday = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 0, minute: 10))!
    let newYearYesterday = calendar.date(from: DateComponents(year: 2025, month: 12, day: 31, hour: 23, minute: 50))!
    let twoYearsAgo = calendar.date(from: DateComponents(year: 2024, month: 12, day: 31, hour: 23, minute: 50))!
    let newYear = HomeMinutes.groups(
      [Meeting(id: UUID(), createdAt: newYearToday), Meeting(id: UUID(), createdAt: newYearYesterday),
       Meeting(id: UUID(), createdAt: twoYearsAgo)],
      now: newYearNow, calendar: calendar, pastLimit: nil)
    precondition(newYear.recent.map(\.title) == ["1月1日（木）", "2025年12月31日（水）"])
    precondition(newYear.past.map(\.title) == ["2024年12月31日（火）"])

    // Leap day remains its own date heading.
    let leapNow = calendar.date(from: DateComponents(year: 2024, month: 3, day: 2, hour: 12))!
    let leapDay = calendar.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 10))!
    let dayBeforeLeap = calendar.date(from: DateComponents(year: 2024, month: 2, day: 28, hour: 10))!
    let leap = HomeMinutes.groups(
      [Meeting(id: UUID(), createdAt: leapDay), Meeting(id: UUID(), createdAt: dayBeforeLeap)],
      now: leapNow, calendar: calendar, pastLimit: nil)
    precondition(leap.past.map(\.title) == ["2月29日（木）", "2月28日（水）"])

    // The same instant is a different calendar day in another timezone.
    let instant = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9, minute: 30))!
    let tokyoLater = calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12))!
    var newYork = Calendar(identifier: .gregorian)
    newYork.timeZone = TimeZone(identifier: "America/New_York")!
    let tokyoGroup = HomeMinutes.groups([Meeting(id: UUID(), createdAt: instant)],
      now: tokyoLater, calendar: calendar, pastLimit: nil)
    let newYorkGroup = HomeMinutes.groups([Meeting(id: UUID(), createdAt: instant)],
      now: tokyoLater, calendar: newYork, pastLimit: nil)
    precondition(tokyoGroup.recent.first?.title == "12月11日（金）")
    precondition(newYorkGroup.recent.first?.title == "12月10日（木）")

    // Large same-day histories stay in one group, with their input order.
    let sameDay = (0..<500).map { Meeting(id: UUID(), createdAt: laterNow.addingTimeInterval(-Double($0) * 60)) }
    let sameDayGroups = HomeMinutes.groups(sameDay, now: laterNow, calendar: calendar, pastLimit: nil)
    precondition(sameDayGroups.recent.count == 1 && sameDayGroups.recent[0].meetings.count == 500)
    precondition(sameDayGroups.recent[0].meetings.map(\.id) == sameDay.map(\.id))

    // Paging boundary: exactly 20 older records has no "more" affordance.
    let exactlyPage = (0..<HomeMinutes.pageSize).map { offset in
      Meeting(id: UUID(), createdAt: now.addingTimeInterval(-Double(offset + 3) * 86_400))
    }
    let exact = HomeMinutes.groups(exactlyPage, now: now, calendar: calendar)
    precondition(exact.past.flatMap(\.meetings).count == HomeMinutes.pageSize && !exact.hasMorePast)

    // The paged path must be an exact prefix of the full scan, including when
    // recent records are interleaved with older history at the input boundary.
    let mixed = [meeting(minutesAgo: 5), meeting(minutesAgo: 2 * 1_440),
      meeting(minutesAgo: 26 * 1_440), meeting(minutesAgo: 3 * 1_440)]
      + (0..<40).map { meeting(minutesAgo: (10 + $0) * 1_440) }
    let mixedFull = HomeMinutes.groups(mixed, now: now, calendar: calendar, pastLimit: nil)
    let mixedPage = HomeMinutes.groups(mixed, now: now, calendar: calendar)
    let fullPastIDs = mixedFull.past.flatMap(\.meetings).map(\.id)
    let pagedPastIDs = mixedPage.past.flatMap(\.meetings).map(\.id)
    precondition(pagedPastIDs == Array(fullPastIDs.prefix(HomeMinutes.pageSize)),
                 "the paged path diverged from the full scan")
    precondition(mixedPage.recent.flatMap(\.meetings).map(\.id)
                 == mixedFull.recent.flatMap(\.meetings).map(\.id))
    precondition(mixedPage.hasMorePast)

    print("HomeMinutesChecks: passed (date identity across years, year labels, year boundaries, leap day, timezone, same-day order, exact paging boundary, paged prefix parity, recent first, has-more, full search, empty)")
  }
}
