import Foundation

@main enum SummaryActionItemDueChecks {
  static func main() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
      calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }
    func day(_ year: Int, _ month: Int, _ day: Int) -> Date { date(year, month, day, hour: 0) }
    func action(_ due: String) -> SummaryActionItem { SummaryActionItem(title: "確認", due: due) }
    let meeting = date(2026, 12, 24, hour: 12) // Thursday noon
    func expect(_ due: String, _ expected: Date?, file: StaticString = #fileID, line: UInt = #line) {
      let actual = action(due).suggestedDueDate(relativeTo: meeting, calendar: calendar)
      precondition(actual == expected, "\(due): expected \(String(describing: expected)), got \(String(describing: actual))", file: file, line: line)
    }

    expect("今日", day(2026, 12, 24))
    expect("本日", day(2026, 12, 24))
    expect("明日", day(2026, 12, 25))
    expect("あした", day(2026, 12, 25))
    expect("あす", day(2026, 12, 25))
    expect("明後日", day(2026, 12, 26))
    expect("あさって", day(2026, 12, 26))

    // A single weekday without a week qualifier is the next occurrence.
    expect("月曜", day(2026, 12, 28))
    expect("火曜日", day(2026, 12, 29))
    expect("金曜", day(2026, 12, 25))
    expect("日曜日", day(2026, 12, 27))

    // 再来週 must be checked before 来週 because it contains that substring.
    expect("来週月曜", day(2026, 12, 28))
    expect("来週日曜日", day(2027, 1, 3))
    expect("翌週火曜", day(2026, 12, 29))
    expect("再来週月曜", day(2027, 1, 4))
    expect("再来週の日曜日", day(2027, 1, 10))
    expect("再来週 月曜日", day(2027, 1, 4))
    expect("今週金曜", day(2026, 12, 25))
    expect("今週日曜", day(2026, 12, 27))
    expect("今週木曜", day(2026, 12, 24))
    expect("今週月曜", nil) // already past in the meeting week

    // Ambiguous, past, recurring and range wording never guesses a date.
    for rejected in ["先週月曜", "先月", "毎週月曜", "毎日", "月曜か火曜", "月曜・火曜", "月曜と火曜日",
                     "来週月曜以降", "来週月曜まで", "来週月曜まで以外", "来週月曜から金曜",
                     "来週月曜頃", "来週月曜前後", "来週月曜を目安", "来週中", "来週", "再来週",
                     "第2月曜", "来週月曜(祝)", "未定", "tbd", "2026/12/28"] {
      expect(rejected, nil)
    }

    // An absolute date still wins and leaves no relative suggestion.
    let absolute = action("2026/12/28")
    precondition(absolute.dueDate(relativeTo: meeting, calendar: calendar) == day(2026, 12, 28))
    precondition(absolute.suggestedDueDate(relativeTo: meeting, calendar: calendar) == nil)
    print("SummaryActionItemDueChecks: PASS; 今日/明日/明後日, single weekday, 今週/来週/翌週/再来週 ordering, past/recurring/multiple-weekday/range ambiguity rejected, absolute dates preserved")
  }
}
