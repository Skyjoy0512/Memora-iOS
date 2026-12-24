import BackgroundTasks
import Foundation
import UIKit

/// Opt-in weekly export into a folder the person chose. The folder may be in
/// iCloud Drive or another provider, so the UI explains that copies leave the
/// device before the folder picker opens.
@MainActor
enum WeeklyBackupService {
  static let taskIdentifier = "app.memora.backup.weekly"
  private static var activeExport: Task<Bool, Never>?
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
    defaults.removeObject(forKey: BackupPreferences.lastAutoExportErrorKey)
    defaults.removeObject(forKey: BackupPreferences.lastAutoExportFailureAtKey)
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
    guard let url = try? URL(resolvingBookmarkData: data, options: [.withoutUI],
                             relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
    if stale {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      guard let refreshed = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) else {
        return nil
      }
      defaults.set(refreshed, forKey: BackupPreferences.weeklyBookmarkKey)
    }
    return url
  }

  static func scheduleNext(now: Date = .now) {
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
    guard isEnabled, resolveFolder() != nil else { return }
    let last = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey)
    let failure = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportFailureAtKey)
    let next = BackupSchedulePolicy.nextAttempt(lastAutoExport: last, lastFailureAt: failure, now: now)
    let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
    request.earliestBeginDate = max(next, now.addingTimeInterval(60))
    try? BGTaskScheduler.shared.submit(request)
  }

  /// Exports when a destination is configured and a week has passed since the
  /// last automatic copy. Concurrent launch/foreground/sheet callers share the
  /// same task instead of starting overlapping copies.
  @discardableResult
  static func exportIfDue(model: MemoraModel, force: Bool = false) async -> Bool {
    guard isEnabled else { return false }
    if let activeExport { return await activeExport.value }
    let work = Task { @MainActor in
      await performExportIfDue(model: model, force: force)
    }
    activeExport = work
    defer { activeExport = nil }
    return await work.value
  }

  private static func performExportIfDue(model: MemoraModel, force: Bool) async -> Bool {
    guard let folder = resolveFolder() else {
      recordFailure("書き出し先のフォルダを開けません。設定で選び直してください。")
      return false
    }
    let now = Date.now
    let last = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey)
    let failureAt = BackupPreferences.date(forKey: BackupPreferences.lastAutoExportFailureAtKey)
    if let failureAt, now.timeIntervalSince(failureAt) < BackupPreferences.failureRetryInterval {
      scheduleNext(now: now)
      return false
    }
    guard BackupSchedulePolicy.isDue(lastAutoExport: last, lastFailureAt: failureAt, now: now, force: force) else {
      scheduleNext(now: now)
      return true
    }
    guard ProtectedDataGate.isAvailable else { return false }
    do {
      _ = try await export(model: model, to: folder)
      scheduleNext()
      return true
    } catch {
      recordFailure(describe(error))
      scheduleNext()
      return false
    }
  }

  @discardableResult
  static func export(model: MemoraModel, to folder: URL) async throws -> URL {
    let accessed = folder.startAccessingSecurityScopedResource()
    defer { if accessed { folder.stopAccessingSecurityScopedResource() } }
    let package = try await model.makeBackupPackage()
    defer { try? FileManager.default.removeItem(at: package) }
    let name = WeeklyBackupFiles.prefix + timestampFormatter.string(from: .now)
    let destination = try await Task.detached(priority: .utility) {
      try WeeklyBackupFiles.copyAndPrune(package: package, folder: folder, name: name)
    }.value
    let now = Date.now
    let defaults = UserDefaults.standard
    defaults.set(now.timeIntervalSince1970, forKey: BackupPreferences.lastAutoExportAtKey)
    BackupPreferences.recordLastBackup(at: now)
    return destination
  }

  private static func recordFailure(_ message: String, now: Date = .now) {
    let defaults = UserDefaults.standard
    defaults.set(message, forKey: BackupPreferences.lastAutoExportErrorKey)
    defaults.set(now.timeIntervalSince1970, forKey: BackupPreferences.lastAutoExportFailureAtKey)
  }

  private static func describe(_ error: any Error) -> String {
    if let backup = error as? BackupPackage.BackupError,
       let description = backup.errorDescription {
      return description
    }
    let nsError = error as NSError
    if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileWriteOutOfSpaceError {
      return "ストレージの空き容量が足りません。不要なデータを削除してお試しください。"
    }
    let message = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
    return message.isEmpty ? "自動バックアップに失敗しました。" : message
  }
}
