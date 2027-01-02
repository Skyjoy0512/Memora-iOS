import Foundation

@main enum BackupScheduleChecks {
  static func main() async throws {
    let now = Date.now
    let hour: TimeInterval = 3_600
    let day: TimeInterval = 86_400

    // New users with no records never see the Home backup reminder.
    precondition(!BackupPreferences.shouldShowHomeReminder(lastBackup: nil, dismissedUntil: nil, now: now, hasRecords: false))
    precondition(BackupPreferences.shouldShowHomeReminder(lastBackup: nil, dismissedUntil: nil, now: now, hasRecords: true))
    precondition(!BackupPreferences.shouldShowHomeReminder(lastBackup: nil, dismissedUntil: now + day, now: now, hasRecords: true))
    precondition(!BackupPreferences.shouldShowHomeReminder(lastBackup: now - 10 * day, dismissedUntil: nil, now: now, hasRecords: true))
    precondition(BackupPreferences.shouldShowHomeReminder(lastBackup: now - 31 * day, dismissedUntil: nil, now: now, hasRecords: true))

    // Weekly scheduling: due once a week, force skips the interval, and a
    // recent failure waits the full retry interval instead of retrying at once.
    precondition(BackupSchedulePolicy.isDue(lastAutoExport: nil, lastFailureAt: nil, now: now, force: false))
    precondition(!BackupSchedulePolicy.isDue(lastAutoExport: now - 3 * day, lastFailureAt: nil, now: now, force: false))
    precondition(BackupSchedulePolicy.isDue(lastAutoExport: now - 3 * day, lastFailureAt: nil, now: now, force: true))
    precondition(BackupSchedulePolicy.isDue(lastAutoExport: now - 8 * day, lastFailureAt: nil, now: now, force: false))
    precondition(!BackupSchedulePolicy.isDue(lastAutoExport: nil, lastFailureAt: now - 10 * 60, now: now, force: true))
    precondition(BackupSchedulePolicy.isDue(lastAutoExport: nil, lastFailureAt: now - 2 * hour, now: now, force: false))

    let nextNoFailure = BackupSchedulePolicy.nextAttempt(lastAutoExport: now - 3 * day, lastFailureAt: nil, now: now)
    precondition(nextNoFailure == now - 3 * day + BackupPreferences.weeklyInterval)
    let nextFailure = BackupSchedulePolicy.nextAttempt(lastAutoExport: now - 10 * day, lastFailureAt: now - 10 * 60, now: now)
    precondition(nextFailure == now - 10 * 60 + BackupPreferences.failureRetryInterval)
    let nextFirst = BackupSchedulePolicy.nextAttempt(lastAutoExport: nil, lastFailureAt: nil, now: now)
    precondition(nextFirst == now + 60)

    // Empty stores never export or prune existing backups.
    precondition(!BackupSchedulePolicy.shouldExport(hasRecords: false, lastAutoExport: nil,
      lastFailureAt: nil, now: now, force: true))
    precondition(BackupSchedulePolicy.shouldExport(hasRecords: true, lastAutoExport: nil,
      lastFailureAt: nil, now: now, force: false))

    // The password marker distinguishes unset from a missing Keychain item.
    precondition(BackupPreferences.resolveWeeklyPassword(marked: false, keychainValue: nil,
      keychainUnavailable: false) == .unset)
    precondition(BackupPreferences.resolveWeeklyPassword(marked: true, keychainValue: nil,
      keychainUnavailable: false) == .missing)
    precondition(BackupPreferences.resolveWeeklyPassword(marked: true, keychainValue: "password",
      keychainUnavailable: false) == .available("password"))
    precondition(BackupPreferences.resolveWeeklyPassword(marked: false, keychainValue: "password",
      keychainUnavailable: false) == .available("password"))
    precondition(BackupPreferences.resolveWeeklyPassword(marked: true, keychainValue: nil,
      keychainUnavailable: true) == .unreadable)

    // Copy and retention only touch backups recorded in LocalStore for this
    // iPhone. Unrecorded backups (another iPhone or pre-update) are preserved.
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("backup-schedule-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let store = LocalStore(fileURL: root.appendingPathComponent("ledger.sqlite"))
    try store.prepare()
    let previousStore = WeeklyBackupLedger.store
    WeeklyBackupLedger.store = store
    defer { WeeklyBackupLedger.store = previousStore }
    let folder = root.appendingPathComponent("destination", isDirectory: true)
    let package = root.appendingPathComponent("package", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
    try Data("manifest".utf8).write(to: package.appendingPathComponent("manifest.json"))
    let unrelated = folder.appendingPathComponent("notes", isDirectory: true)
    try FileManager.default.createDirectory(at: unrelated, withIntermediateDirectories: true)
    let foreignNames = (0..<3).map { "Memora-Backup-2025010\($0)-000000" }
    for (index, name) in foreignNames.enumerated() {
      let old = folder.appendingPathComponent(name, isDirectory: true)
      try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
      try Data("foreign".utf8).write(to: old.appendingPathComponent("manifest.json"))
      try FileManager.default.setAttributes(
        [.modificationDate: now.addingTimeInterval(Double(index - 20) * day)],
        ofItemAtPath: old.path)
    }
    var created: [URL] = []
    for index in 0..<4 {
      let name = "Memora-Backup-2026122\(index)-000000"
      let url = try WeeklyBackupFiles.copyAndPrune(package: package, folder: folder, name: name)
      try FileManager.default.setAttributes(
        [.modificationDate: now.addingTimeInterval(Double(index) * day)],
        ofItemAtPath: url.path)
      created.append(url)
    }
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    let recorded = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter {
      $0.hasPrefix(WeeklyBackupFiles.prefix) && !foreignNames.contains($0)
    }
    precondition(recorded.count == BackupPreferences.retentionCount, "recorded backups should keep exactly three")
    precondition(!FileManager.default.fileExists(atPath: created[0].path), "oldest recorded backup should be pruned")
    for name in foreignNames {
      precondition(names.contains(name), "unrecorded backup from another iPhone must remain: \(name)")
    }
    precondition(names.contains("notes"), "unrelated destination content must be untouched")

    // A partial copy from an interrupted run is never counted as a backup and
    // is removed on the next pass; completed and unrecorded backups stay.
    let partial = folder.appendingPathComponent(WeeklyBackupFiles.partialPrefix + "interrupted", isDirectory: true)
    try FileManager.default.createDirectory(at: partial, withIntermediateDirectories: true)
    try Data("partial".utf8).write(to: partial.appendingPathComponent("manifest.json"))
    let completedBefore = names.filter { $0.hasPrefix(WeeklyBackupFiles.prefix) && !$0.hasPrefix(WeeklyBackupFiles.partialPrefix) }.sorted()
    WeeklyBackupFiles.prune(in: folder)
    let afterPartialPrune = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    precondition(!afterPartialPrune.contains(partial.lastPathComponent), "partial copy must be cleaned")
    precondition(afterPartialPrune.contains("notes"), "unrelated folder must remain")
    for name in completedBefore {
      precondition(afterPartialPrune.contains(name), "completed or unrecorded backup \(name) must remain")
    }

    // An unreadable ledger deletes nothing, even a partial-looking name.
    let unreadable = LocalStore(fileURL: root.appendingPathComponent("unreadable.sqlite"))
    WeeklyBackupLedger.store = unreadable
    let partialUnreadable = folder.appendingPathComponent(WeeklyBackupFiles.partialPrefix + "unreadable", isDirectory: true)
    try FileManager.default.createDirectory(at: partialUnreadable, withIntermediateDirectories: true)
    let beforeUnreadable = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
    WeeklyBackupFiles.prune(in: folder)
    let afterUnreadable = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
    precondition(afterUnreadable == beforeUnreadable, "unreadable ledger must not delete anything")
    try FileManager.default.removeItem(at: partialUnreadable)
    WeeklyBackupLedger.store = store

    // A cancelled copy stops and leaves no partial folder or damaged backup.
    let cancelPackage = root.appendingPathComponent("cancel-package", isDirectory: true)
    try FileManager.default.createDirectory(at: cancelPackage, withIntermediateDirectories: true)
    try Data(repeating: 0x41, count: 8 * 1024 * 1024).write(to: cancelPackage.appendingPathComponent("large.bin"))
    let existingBackups = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path).filter {
      $0.hasPrefix(WeeklyBackupFiles.prefix) && !$0.hasPrefix(WeeklyBackupFiles.partialPrefix)
    })
    let copyTask = Task.detached {
      try WeeklyBackupFiles.copyAndPrune(package: cancelPackage, folder: folder, name: "Memora-Backup-20270101-000000")
    }
    copyTask.cancel()
    var cancelled = false
    do { _ = try await copyTask.value } catch is CancellationError { cancelled = true } catch {}
    precondition(cancelled, "cancelled copy must report cancellation")
    let afterCancel = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    precondition(!afterCancel.contains { $0.hasPrefix(WeeklyBackupFiles.partialPrefix) },
                 "cancelled copy left a partial folder")
    let remainingBackups = Set(afterCancel.filter {
      $0.hasPrefix(WeeklyBackupFiles.prefix) && !$0.hasPrefix(WeeklyBackupFiles.partialPrefix)
    })
    precondition(existingBackups.isSubset(of: remainingBackups),
                 "cancelled copy removed an existing completed backup")

    // A copy failure (for example a lock interruption mid-copy) leaves no
    // unfinished folder and keeps existing backups untouched.
    let brokenPackage = root.appendingPathComponent("broken-package", isDirectory: true)
    try FileManager.default.createDirectory(at: brokenPackage, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
      at: brokenPackage.appendingPathComponent("link"),
      withDestinationURL: root)
    let beforeFailure = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
    do {
      _ = try WeeklyBackupFiles.copyAndPrune(
        package: brokenPackage, folder: folder, name: "Memora-Backup-20270102-000000")
      preconditionFailure("copy of a symlink package must fail")
    } catch {}
    let afterFailure = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
    precondition(afterFailure == beforeFailure,
                 "failed copy left a partial folder or changed existing backups")
    print("BackupScheduleChecks: PASS; zero-record Home reminder hidden, empty-store guard, password marker resolution, weekly/failure backoff policy, LocalStore-recorded prune keeps three newest while preserving unrecorded backups, unreadable ledger deletes nothing, cancellable/failed copy cleans own partials")
}
}
