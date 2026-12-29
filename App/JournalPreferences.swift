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
  static let keptQuotesKey = "memora.journal.keptQuotes"
  static let healthReviewKey = "memora.journal.healthReviewEnabled"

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

  /// The word kept from the recap of `date`, if one is stored on this device.
  static func keptQuote(on date: Date, calendar: Calendar = .current) -> JournalKeptQuote? {
    storedKeptQuotes()[dayKey(date, calendar: calendar)]
  }

  /// Stores a kept word and reports whether it can be read back. The recap
  /// only shows 「残しました」 when this returns true.
  @discardableResult
  static func keepQuote(_ quote: JournalKeptQuote, on date: Date,
                        calendar: Calendar = .current) -> Bool {
    var quotes = storedKeptQuotes()
    quotes[dayKey(date, calendar: calendar)] = quote
    guard let data = try? JSONEncoder().encode(quotes) else { return false }
    UserDefaults.standard.set(data, forKey: keptQuotesKey)
    return storedKeptQuotes()[dayKey(date, calendar: calendar)] == quote
  }

  /// Removes the kept word for `date`. Returns true when it is no longer stored.
  @discardableResult
  static func removeKeptQuote(on date: Date, calendar: Calendar = .current) -> Bool {
    var quotes = storedKeptQuotes()
    let key = dayKey(date, calendar: calendar)
    guard quotes.removeValue(forKey: key) != nil else { return true }
    guard let data = try? JSONEncoder().encode(quotes) else { return false }
    UserDefaults.standard.set(data, forKey: keptQuotesKey)
    return storedKeptQuotes()[key] == nil
  }

  /// Every kept word, for a backup.
  static func allKeptQuotes() -> [String: JournalKeptQuote] { storedKeptQuotes() }

  /// Puts back the words a backup carried. A word already kept on this device wins.
  static func restoreKeptQuotes(_ quotes: [String: JournalKeptQuote]) {
    guard !quotes.isEmpty else { return }
    let merged = quotes.merging(storedKeptQuotes()) { _, current in current }
    guard let data = try? JSONEncoder().encode(merged) else { return }
    UserDefaults.standard.set(data, forKey: keptQuotesKey)
  }

  private static func dayKey(_ date: Date, calendar: Calendar) -> String {
    String(Int(calendar.startOfDay(for: date).timeIntervalSince1970))
  }

  private static func storedKeptQuotes() -> [String: JournalKeptQuote] {
    guard let data = UserDefaults.standard.data(forKey: keptQuotesKey),
          let quotes = try? JSONDecoder().decode([String: JournalKeptQuote].self, from: data) else {
      return [:]
    }
    return quotes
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
