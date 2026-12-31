import Foundation

/// The two notices a person can turn on: ten minutes before a meeting, and in
/// the evening. Both are off until they are switched on, and neither is sent
/// when there is nothing to say.
enum DailyNotice {
  static let beforeMeetingKey = "memora.notice.beforeMeeting"
  static let eveningKey = "memora.notice.evening"
  static let meetingIdentifier = "memora.notice.meeting"
  static let eveningIdentifier = "memora.notice.evening.today"
  static let kindKey = "dailyNotice"
  static let leadMinutes = 10

  struct Content: Equatable, Sendable {
    var title: String
    var body: String
    var fireDate: Date
  }

  /// Nothing left from last time means nothing to prepare, so no notice.
  static func beforeMeeting(title: String, start: Date, openQuestions: [String], ownTasks: Int,
                            isLocked: Bool, now: Date = .now) -> Content? {
    let fireDate = start.addingTimeInterval(-Double(leadMinutes) * 60)
    guard fireDate > now, !openQuestions.isEmpty || ownTasks > 0 else { return nil }
    let time = clock(start)
    // A locked app keeps names and topics off the Lock Screen.
    guard !isLocked else {
      return .init(title: "\(time)から会議です", body: "前回の続きがあります。", fireDate: fireDate)
    }
    var parts: [String] = []
    if let first = openQuestions.first {
      parts.append(openQuestions.count == 1 ? "前回は「\(first)」が決まっていません。"
        : "前回は「\(first)」など\(openQuestions.count)つが決まっていません。")
    }
    if ownTasks > 0 { parts.append("自分の宿題は\(ownTasks)つ残っています。") }
    return .init(title: "\(time) \(title)", body: parts.joined(), fireDate: fireDate)
  }

  /// A day with no meeting and no finished task stays quiet.
  static func evening(meetings: Int, finished: Int, tomorrow: Date?, minutes: Int,
                      now: Date = .now, calendar: Calendar = .current) -> Content? {
    guard meetings > 0 || finished > 0,
          let fireDate = calendar.date(byAdding: .minute, value: minutes, to: calendar.startOfDay(for: now)),
          fireDate > now else { return nil }
    var parts: [String] = []
    if meetings > 0 { parts.append("会議は\(meetings)つ") }
    if finished > 0 { parts.append("終わったタスクは\(finished)つ") }
    var body = parts.joined(separator: "、") + "。"
    if let tomorrow { body += "明日は\(clock(tomorrow, calendar: calendar))からです。" }
    return .init(title: "今日の終わりに", body: body, fireDate: fireDate)
  }

  private static func clock(_ date: Date, calendar: Calendar = .current) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return "\(parts.hour ?? 0):" + String(format: "%02d", parts.minute ?? 0)
  }
}
