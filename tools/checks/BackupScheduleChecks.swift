import Foundation

@main enum BackupScheduleChecks {
  static func main() throws {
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

    // Copy and retention run as pure file work (used off the main actor).
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("backup-schedule-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appendingPathComponent("destination", isDirectory: true)
    let package = root.appendingPathComponent("package", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
    try Data("manifest".utf8).write(to: package.appendingPathComponent("manifest.json"))
    let unrelated = folder.appendingPathComponent("notes", isDirectory: true)
    try FileManager.default.createDirectory(at: unrelated, withIntermediateDirectories: true)
    for index in 0..<4 {
      let old = folder.appendingPathComponent("Memora-Backup-2026010\(index)-000000", isDirectory: true)
      try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
      try FileManager.default.setAttributes(
        [.modificationDate: now.addingTimeInterval(Double(index - 10) * day)],
        ofItemAtPath: old.path)
    }
    let first = try WeeklyBackupFiles.copyAndPrune(package: package, folder: folder, name: "Memora-Backup-20261224-000000")
    let second = try WeeklyBackupFiles.copyAndPrune(package: package, folder: folder, name: "Memora-Backup-20261224-000000")
    precondition(first != second && FileManager.default.fileExists(atPath: first.appendingPathComponent("manifest.json").path))
    precondition(FileManager.default.fileExists(atPath: second.appendingPathComponent("manifest.json").path))
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    let backups = names.filter { $0.hasPrefix("Memora-Backup-") }
    precondition(backups.count == BackupPreferences.retentionCount, "retention should keep exactly three backups")
    precondition(names.contains("notes"), "unrelated destination content must be untouched")
    precondition(!backups.contains("Memora-Backup-20260100-000000"), "oldest backup should be pruned")
    print("BackupScheduleChecks: PASS; zero-record Home reminder hidden, weekly/failure backoff policy, off-main copy/prune keeps three newest and leaves unrelated files")
  }
}
