import Foundation

/// Whether drafts are prepared ahead, and how many a month. Nothing is made
/// until the person has said yes once.
enum TaskDraftPreferences {
  enum Choice: String {
    case undecided, on, off
  }

  static let choiceKey = "memora.taskDrafts.choice"
  static let monthlyLimitKey = "memora.taskDrafts.monthlyLimit"
  static let declinedTasksKey = "memora.taskDrafts.declined"
  static let limits = [10, 30, 100]
  static let defaultLimit = 30

  static func choice(_ defaults: UserDefaults = .standard) -> Choice {
    defaults.string(forKey: choiceKey).flatMap(Choice.init) ?? .undecided
  }

  static func setChoice(_ choice: Choice, defaults: UserDefaults = .standard) {
    defaults.set(choice.rawValue, forKey: choiceKey)
  }

  static func limit(_ defaults: UserDefaults = .standard) -> Int {
    let value = defaults.integer(forKey: monthlyLimitKey)
    return limits.contains(value) ? value : defaultLimit
  }

  static func countKey(for date: Date, calendar: Calendar = .current) -> String {
    let parts = calendar.dateComponents([.year, .month], from: date)
    return String(format: "memora.taskDrafts.count.%04d-%02d", parts.year ?? 0, parts.month ?? 0)
  }

  static func madeThisMonth(now: Date = .now, defaults: UserDefaults = .standard) -> Int {
    defaults.integer(forKey: countKey(for: now))
  }

  static func hasRoom(now: Date = .now, defaults: UserDefaults = .standard) -> Bool {
    madeThisMonth(now: now, defaults: defaults) < limit(defaults)
  }

  /// Counted when a request starts, so a failed answer still uses its place.
  static func countOne(now: Date = .now, defaults: UserDefaults = .standard) {
    defaults.set(madeThisMonth(now: now, defaults: defaults) + 1, forKey: countKey(for: now))
  }

  static func isDeclined(_ taskID: UUID, defaults: UserDefaults = .standard) -> Bool {
    (defaults.stringArray(forKey: declinedTasksKey) ?? []).contains(taskID.uuidString)
  }

  static func decline(_ taskID: UUID, defaults: UserDefaults = .standard) {
    var ids = defaults.stringArray(forKey: declinedTasksKey) ?? []
    guard !ids.contains(taskID.uuidString) else { return }
    ids.append(taskID.uuidString)
    defaults.set(Array(ids.suffix(500)), forKey: declinedTasksKey)
  }
}
