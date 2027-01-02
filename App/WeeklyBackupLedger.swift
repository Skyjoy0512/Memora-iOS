import Foundation

/// Names of weekly backup packages created by this app on this iPhone. They
/// live in LocalStore, which is excluded from device backups, so pruning only
/// touches backups recorded here and never another iPhone's or an older
/// pre-update backup.
enum WeeklyBackupLedger {
  static let storeKey = "memora.weeklyBackup.ownedNames"
  nonisolated(unsafe) static var store: LocalStore = .shared

  static func recordedNames() -> [String]? {
    switch store.readOutcome(storeKey) {
    case .missing:
      return []
    case .failed:
      return nil
    case .data(let data):
      guard let names = try? JSONDecoder().decode([String].self, from: data),
            names.allSatisfy(isValidName) else { return nil }
      return names
    }
  }

  @discardableResult
  static func record(_ name: String) -> Bool {
    guard isValidName(name), var names = recordedNames(), !names.contains(name) else { return false }
    names.append(name)
    guard let data = try? JSONEncoder().encode(names) else { return false }
    do {
      try store.write(storeKey, data: data)
      return true
    } catch {
      return false
    }
  }

  static func isValidName(_ name: String) -> Bool {
    name.hasPrefix(WeeklyBackupFiles.prefix)
      && !name.hasPrefix(WeeklyBackupFiles.partialPrefix)
      && !name.contains("/")
      && !name.contains("\\")
      && !name.contains("\0")
  }
}
