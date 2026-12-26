import Foundation

/// Local settings for the journal. Only preferences live here; records stay in
/// the model's stores and are never rewritten by these flags.
enum JournalPreferences {
  static let startedKey = "memora.journal.started"
  static let includeRecordingsKey = "memora.journal.includeRecordings"
  static let includeCalendarKey = "memora.journal.includeCalendar"
  static let includePhotosKey = "memora.journal.includePhotos"
  static let announceRecordingKey = "memora.journal.announceRecording"
  static let recapTimeMinutesKey = "memora.journal.recapTimeMinutes"
  static let hiddenIDsKey = "memora.journal.hiddenIDs"

  static let defaultRecapTimeMinutes = 21 * 60

  static func ids(from value: String) -> Set<String> {
    Set(value.split(separator: "\n").map(String.init))
  }

  static func hide(_ id: String) {
    var ids = ids(from: UserDefaults.standard.string(forKey: hiddenIDsKey) ?? "")
    guard ids.insert(id).inserted else { return }
    UserDefaults.standard.set(ids.sorted().joined(separator: "\n"), forKey: hiddenIDsKey)
  }

  static func unhide(_ id: String) {
    var ids = ids(from: UserDefaults.standard.string(forKey: hiddenIDsKey) ?? "")
    guard ids.remove(id) != nil else { return }
    UserDefaults.standard.set(ids.sorted().joined(separator: "\n"), forKey: hiddenIDsKey)
  }

  /// `21:00` from minutes after midnight.
  static func timeText(minutes: Int) -> String {
    let value = max(0, min(24 * 60 - 1, minutes))
    return String(format: "%02d:%02d", value / 60, value % 60)
  }

  /// A stored time as a Date on today's calendar, for the wheel picker.
  static func timeDate(minutes: Int, calendar: Calendar = .current) -> Date {
    let start = calendar.startOfDay(for: .now)
    return calendar.date(byAdding: .minute, value: max(0, min(24 * 60 - 1, minutes)), to: start) ?? start
  }

  static func minutes(from date: Date, calendar: Calendar = .current) -> Int {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
  }

  /// `12月25日(金)` in the app's Japanese calendar.
  static func dayLabel(_ date: Date, calendar: Calendar = .current) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = calendar
    formatter.dateFormat = "M月d日(E)"
    return formatter.string(from: date)
  }
}
