import BackgroundTasks
import Foundation
import UIKit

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
  static let reminderInterval: TimeInterval = 30 * 24 * 60 * 60
  static let weeklyInterval: TimeInterval = 7 * 24 * 60 * 60
  static let retentionCount = 3

  static func date(forKey key: String, defaults: UserDefaults = .standard) -> Date? {
    let value = defaults.double(forKey: key)
    return value > 0 ? Date(timeIntervalSince1970: value) : nil
  }

  static func recordLastBackup(at date: Date = .now, defaults: UserDefaults = .standard) {
    defaults.set(date.timeIntervalSince1970, forKey: lastExportedAtKey)
    defaults.removeObject(forKey: lastAutoExportErrorKey)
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

  static func shouldShowHomeReminder(lastBackup: Date?, dismissedUntil: Date?, now: Date) -> Bool {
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
}

/// Opt-in weekly export into a folder the person chose. The folder may be in
/// iCloud Drive or another provider, so the UI explains that copies leave the
/// device before the folder picker opens.
@MainActor
enum WeeklyBackupService {
  static let taskIdentifier = "app.memora.backup.weekly"
  private static let prefix = "Memora-Backup-"
  private static let timestampFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "yyyyMMdd-HHmmss"
    return formatter
  }()

  static var isEnabled: Bool {
    UserDefaults.standard.bool(forKey: BackupPreferences.weeklyEnabledKey)
  }

  static var folderName: String? {
    UserDefaults.standard.string(forKey: BackupPreferences.weeklyFolderNameKey)
  }

  static func saveBookmark(for url: URL) throws {
    let accessed = url.startAccessingSecurityScopedResource()
    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
    let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    let defaults = UserDefaults.standard
    defaults.set(data, forKey: BackupPreferences.weeklyBookmarkKey)
    defaults.set(url.lastPathComponent, forKey: BackupPreferences.weeklyFolderNameKey)
    defaults.set(true, forKey: BackupPreferences.weeklyEnabledKey)
  }

  static func disable() {
    let defaults = UserDefaults.standard
    defaults.set(false, forKey: BackupPreferences.weeklyEnabledKey)
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
  }

  static func resolveFolder() -> URL? {
    let defaults = UserDefaults.standard
    guard let data = defaults.data(forKey: BackupPreferences.weeklyBookmarkKey) else { return nil }
    var stale = false
    return try? URL(resolvingBookmarkData: data, options: [.withoutUI],
                    relativeTo: nil, bookmarkDataIsStale: &stale)
  }

  static func scheduleNext(now: Date = .now) {
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
    guard isEnabled, resolveFolder() != nil else { return }
    let last = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey)
    let next = last.map { $0.addingTimeInterval(BackupPreferences.weeklyInterval) } ?? now
    let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
    request.earliestBeginDate = max(next, now.addingTimeInterval(60))
    try? BGTaskScheduler.shared.submit(request)
  }

  /// Exports when a destination is configured and a week has passed since the
  /// last automatic copy. Returns true when the backup is current afterwards.
  @discardableResult
  static func exportIfDue(model: MemoraModel, force: Bool = false) async -> Bool {
    guard isEnabled, let folder = resolveFolder() else { return false }
    let last = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey)
    guard force || BackupPreferences.isWeeklyExportDue(lastAutoExport: last, now: .now) else {
      scheduleNext()
      return true
    }
    guard ProtectedDataGate.isAvailable else { return false }
    do {
      _ = try await export(model: model, to: folder)
      WeeklyBackupService.scheduleNext()
      return true
    } catch {
      UserDefaults.standard.set(error.localizedDescription, forKey: BackupPreferences.lastAutoExportErrorKey)
      WeeklyBackupService.scheduleNext()
      return false
    }
  }

  @discardableResult
  static func export(model: MemoraModel, to folder: URL) async throws -> URL {
    let accessed = folder.startAccessingSecurityScopedResource()
    defer { if accessed { folder.stopAccessingSecurityScopedResource() } }
    let package = try await model.makeBackupPackage()
    defer { try? FileManager.default.removeItem(at: package) }
    let name = prefix + timestampFormatter.string(from: .now)
    var destination = folder.appendingPathComponent(name, isDirectory: true)
    if FileManager.default.fileExists(atPath: destination.path) {
      destination = folder.appendingPathComponent(name + "-" + UUID().uuidString.prefix(8), isDirectory: true)
    }
    try FileManager.default.copyItem(at: package, to: destination)
    prune(in: folder)
    let now = Date.now
    let defaults = UserDefaults.standard
    defaults.set(now.timeIntervalSince1970, forKey: BackupPreferences.lastAutoExportAtKey)
    BackupPreferences.recordLastBackup(at: now)
    return destination
  }

  /// Keeps the newest three automatic backup packages created by Memora and
  /// leaves every other file or folder in the chosen destination untouched.
  static func prune(in folder: URL) {
    let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey]
    guard let entries = try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return }
    let backups = entries.filter { $0.lastPathComponent.hasPrefix(prefix) }
      .sorted { lhs, rhs in
        let left = (try? lhs.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
        let right = (try? rhs.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
        if left != right { return left > right }
        return lhs.lastPathComponent > rhs.lastPathComponent
      }
    for url in backups.dropFirst(BackupPreferences.retentionCount) {
      try? FileManager.default.removeItem(at: url)
    }
  }
}
