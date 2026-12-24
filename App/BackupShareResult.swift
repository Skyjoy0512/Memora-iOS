import Foundation

/// A shared backup is only recorded after UIActivityViewController reports a
/// completed share, never on cancel or dismissal.
enum BackupShareResult {
  static func shouldRecord(completed: Bool, isBackup: Bool) -> Bool {
    completed && isBackup
  }
}
