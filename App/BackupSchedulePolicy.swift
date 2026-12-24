import Foundation

/// Pure scheduling decisions for the weekly backup. A recent failure waits a
/// full retry interval instead of retrying on every launch or foreground event.
enum BackupSchedulePolicy {
  static func isDue(lastAutoExport: Date?, lastFailureAt: Date?, now: Date, force: Bool,
                    weeklyInterval: TimeInterval = BackupPreferences.weeklyInterval,
                    failureRetryInterval: TimeInterval = BackupPreferences.failureRetryInterval) -> Bool {
    if let lastFailureAt, now.timeIntervalSince(lastFailureAt) < failureRetryInterval { return false }
    if force { return true }
    guard let lastAutoExport else { return true }
    return now.timeIntervalSince(lastAutoExport) >= weeklyInterval
  }

  static func nextAttempt(lastAutoExport: Date?, lastFailureAt: Date?, now: Date,
                          weeklyInterval: TimeInterval = BackupPreferences.weeklyInterval,
                          failureRetryInterval: TimeInterval = BackupPreferences.failureRetryInterval) -> Date {
    var candidates = [now.addingTimeInterval(60)]
    if let lastAutoExport { candidates.append(lastAutoExport.addingTimeInterval(weeklyInterval)) }
    if let lastFailureAt { candidates.append(lastFailureAt.addingTimeInterval(failureRetryInterval)) }
    return candidates.max() ?? now.addingTimeInterval(60)
  }
}

/// File work for weekly backups. Kept nonisolated so copying and pruning run
/// off the main actor even when triggered from a launch, foreground or sheet.
enum WeeklyBackupFiles {
  static let prefix = "Memora-Backup-"

  static func copyAndPrune(package: URL, folder: URL, name: String) throws -> URL {
    let manager = FileManager.default
    var destination = folder.appendingPathComponent(name, isDirectory: true)
    if manager.fileExists(atPath: destination.path) {
      destination = folder.appendingPathComponent(name + "-" + UUID().uuidString.prefix(8), isDirectory: true)
    }
    do {
      try manager.copyItem(at: package, to: destination)
    } catch {
      try? manager.removeItem(at: destination)
      throw error
    }
    prune(in: folder)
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
