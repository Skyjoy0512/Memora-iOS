import Foundation

/// Local-only backup metadata: timestamps, the one Home reminder, and the
/// opt-in weekly export destination. No backup content or key is stored here.
enum BackupPreferences {
  static let lastExportedAtKey = "memora.backup.lastExportedAt"
  static let reminderDismissedUntilKey = "memora.backup.homeReminderDismissedUntil"
  static let weeklyEnabledKey = "memora.backup.weeklyAutoEnabled"
  static let weeklyBookmarkKey = "memora.backup.weeklyFolderBookmark"
  static let weeklyFolderNameKey = "memora.backup.weeklyFolderName"
  static let lastAutoExportAtKey = "memora.backup.lastAutoExportAt"
  static let lastAutoExportErrorKey = "memora.backup.lastAutoExportError"
  static let lastAutoExportFailureAtKey = "memora.backup.lastAutoExportFailureAt"
  static let reminderInterval: TimeInterval = 30 * 24 * 60 * 60
  static let weeklyInterval: TimeInterval = 7 * 24 * 60 * 60
  static let failureRetryInterval: TimeInterval = 60 * 60
  static let retentionCount = 3
  /// Keychain account for the weekly backup password. It is never stored in
  /// UserDefaults, logs or a package.
  static let weeklyPasswordAccount = "backup.weekly.password"
  /// Marker that a weekly password was set. The password itself stays in the
  /// Keychain; this flag only lets the app detect a missing Keychain item
  /// instead of silently falling back to an unencrypted export.
  static let weeklyPasswordConfiguredKey = "memora.backup.weeklyPasswordConfigured"

  static func date(forKey key: String, defaults: UserDefaults = .standard) -> Date? {
    let value = defaults.double(forKey: key)
    return value > 0 ? Date(timeIntervalSince1970: value) : nil
  }

  static func recordLastBackup(at date: Date = .now, defaults: UserDefaults = .standard) {
    defaults.set(date.timeIntervalSince1970, forKey: lastExportedAtKey)
    defaults.removeObject(forKey: lastAutoExportErrorKey)
    defaults.removeObject(forKey: lastAutoExportFailureAtKey)
  }

  static func ageDays(since date: Date?, now: Date = .now, calendar: Calendar = .current) -> Int? {
    guard let date else { return nil }
    return max(0, calendar.dateComponents([.day],
      from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0)
  }

  static func ageText(since date: Date?, now: Date = .now, calendar: Calendar = .current) -> String {
    guard let days = ageDays(since: date, now: now, calendar: calendar) else { return "まだありません" }
    return "\(days)日前"
  }

  static func shouldShowHomeReminder(lastBackup: Date?, dismissedUntil: Date?, now: Date,
                                     hasRecords: Bool = true) -> Bool {
    guard hasRecords else { return false }
    if let dismissedUntil, dismissedUntil > now { return false }
    guard let lastBackup else { return true }
    return now.timeIntervalSince(lastBackup) > reminderInterval
  }

  static func dismissHomeReminder(now: Date = .now, defaults: UserDefaults = .standard) {
    defaults.set(now.addingTimeInterval(reminderInterval).timeIntervalSince1970,
                 forKey: reminderDismissedUntilKey)
  }

  static func isWeeklyExportDue(lastAutoExport: Date?, now: Date) -> Bool {
    guard let lastAutoExport else { return true }
    return now.timeIntervalSince(lastAutoExport) >= weeklyInterval
  }

  enum WeeklyPasswordState: Equatable {
    case unset
    case available(String)
    case unreadable
    case missing
  }

  /// Resolves the saved password marker together with the Keychain answer.
  /// A missing Keychain item with a set marker is a failure, never a plaintext
  /// fallback; an existing password from before the marker was added is
  /// adopted as configured.
  static func resolveWeeklyPassword(marked: Bool, keychainValue: String?, keychainUnavailable: Bool) -> WeeklyPasswordState {
    if keychainUnavailable { return .unreadable }
    guard let keychainValue, !keychainValue.isEmpty else {
      return marked ? .missing : .unset
    }
    return .available(keychainValue)
  }
}
