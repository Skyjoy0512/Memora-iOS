import Foundation

/// How a coming event's day and time read, shared by the card and the sheet
/// that asks how to record it.
enum UpcomingMeetingFormat {
  /// 今日 / 明日 for the next two days, otherwise the date and weekday.
  static func day(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "今日" }
    if calendar.isDateInTomorrow(date) { return "明日" }
    return date.formatted(.dateTime.month(.defaultDigits).day().weekday(.abbreviated))
  }

  static func timeRange(_ meeting: UpcomingMeeting) -> String {
    timeRange(start: meeting.start, end: meeting.end)
  }

  static func timeRange(start: Date, end: Date) -> String {
    "\(MemoraFormat.meetingTime(start))〜\(MemoraFormat.meetingTime(end))"
  }

  /// `12月25日(金) 19:00〜19:30` on the recording sheet.
  static func dateAndTime(_ meeting: UpcomingMeeting) -> String {
    "\(dateText(meeting.start)) \(timeRange(meeting))"
  }

  /// `12月25日(金)`.
  static func dateText(_ date: Date) -> String {
    dayFormatter.string(from: date)
  }

  private static let dayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M月d日(E)"
    return formatter
  }()
}
