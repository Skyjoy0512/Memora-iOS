import Foundation

/// Pure scheduling decisions for the weekly backup. A recent failure waits a
/// full retry interval instead of retrying on every launch or foreground event.
enum BackupSchedulePolicy {
  static func shouldExport(hasRecords: Bool, lastAutoExport: Date?, lastFailureAt: Date?, now: Date, force: Bool,
                           weeklyInterval: TimeInterval = BackupPreferences.weeklyInterval,
                           failureRetryInterval: TimeInterval = BackupPreferences.failureRetryInterval) -> Bool {
    guard hasRecords else { return false }
    return isDue(lastAutoExport: lastAutoExport, lastFailureAt: lastFailureAt, now: now, force: force,
                 weeklyInterval: weeklyInterval, failureRetryInterval: failureRetryInterval)
  }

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
  static let partialPrefix = prefix + ".partial-"

  static func copyAndPrune(package: URL, folder: URL, name: String) throws -> URL {
    try Task.checkCancellation()
    let manager = FileManager.default
    // Only leftovers made by this app's own interrupted copies are removed, and
    // only while the ownership ledger is readable.
    if WeeklyBackupLedger.recordedNames() != nil {
      removePartialCopies(in: folder)
    }
    var destination = folder.appendingPathComponent(name, isDirectory: true)
    if manager.fileExists(atPath: destination.path) {
      destination = folder.appendingPathComponent(name + "-" + UUID().uuidString.prefix(8), isDirectory: true)
    }
    let partial = folder.appendingPathComponent(partialPrefix + UUID().uuidString, isDirectory: true)
    do {
      try copyDirectory(package, to: partial)
      try Task.checkCancellation()
      try manager.moveItem(at: partial, to: destination)
    } catch {
      try? manager.removeItem(at: partial)
      throw error
    }
    WeeklyBackupLedger.record(destination.lastPathComponent)
    prune(in: folder)
    return destination
  }

  /// Keeps the newest three completed automatic backup packages recorded by
  /// this iPhone, removes this app's own leftover partial copies, and leaves
  /// every unrecorded file or folder in the chosen destination untouched.
  /// An unreadable ownership ledger means nothing is deleted.
  static func prune(in folder: URL) {
    guard let recorded = WeeklyBackupLedger.recordedNames() else { return }
    removePartialCopies(in: folder)
    let recordedSet = Set(recorded)
    let keys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey]
    guard let entries = try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return }
    let backups = entries.filter {
      let name = $0.lastPathComponent
      guard recordedSet.contains(name), name.hasPrefix(prefix), !name.hasPrefix(partialPrefix) else { return false }
      return (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }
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

  private static func removePartialCopies(in folder: URL) {
    guard let entries = try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return }
    for url in entries where url.lastPathComponent.hasPrefix(partialPrefix) {
      try? FileManager.default.removeItem(at: url)
    }
  }

  private static func copyDirectory(_ source: URL, to destination: URL) throws {
    try Task.checkCancellation()
    let manager = FileManager.default
    let values = try source.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey])
    guard values.isSymbolicLink != true else { throw CocoaError(.fileReadUnknown) }
    if values.isDirectory == true {
      try manager.createDirectory(at: destination, withIntermediateDirectories: true)
      for child in try manager.contentsOfDirectory(at: source, includingPropertiesForKeys: nil).sorted(by: {
        $0.lastPathComponent < $1.lastPathComponent
      }) {
        try copyDirectory(child, to: destination.appendingPathComponent(child.lastPathComponent))
      }
      return
    }
    guard values.isRegularFile == true else { throw CocoaError(.fileReadUnknown) }
    guard manager.createFile(atPath: destination.path, contents: nil) else {
      throw CocoaError(.fileWriteUnknown)
    }
    let reader = try FileHandle(forReadingFrom: source)
    let writer = try FileHandle(forWritingTo: destination)
    defer { try? reader.close(); try? writer.close() }
    while true {
      try Task.checkCancellation()
      let bytes = try reader.read(upToCount: 64 * 1024) ?? Data()
      if bytes.isEmpty { break }
      try writer.write(contentsOf: bytes)
    }
    try writer.synchronize()
  }
}
