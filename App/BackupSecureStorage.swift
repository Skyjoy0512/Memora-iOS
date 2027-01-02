import Foundation

/// Temporary plaintext packages and decrypted backups live in one protected,
/// backup-excluded folder. Every operation removes its own session; anything
/// left by a forced quit is removed on the next launch.
enum BackupSecureStorage {
  static var root: URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("MemoraBackupWork", isDirectory: true)
  }

  static func cleanupStale() {
    let manager = FileManager.default
    guard manager.fileExists(atPath: root.path) else { return }
    try? manager.removeItem(at: root)
  }

  static func makeSession() throws -> URL {
    let manager = FileManager.default
    let root = root
    do {
      try manager.createDirectory(at: root, withIntermediateDirectories: true)
      applyProtection(to: root)
      applyBackupExclusion(to: root)
      let session = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
      try manager.createDirectory(at: session, withIntermediateDirectories: true)
      applyProtection(to: session)
      applyBackupExclusion(to: session)
      return session
    } catch {
      throw BackupPackage.BackupError.unreadable
    }
  }

  static func withSession<T>(_ body: (URL) throws -> T) throws -> T {
    let session = try makeSession()
    defer { try? FileManager.default.removeItem(at: session) }
    return try body(session)
  }

  static func protectTree(at url: URL) {
    applyProtection(to: url)
    applyBackupExclusion(to: url)
    guard let enumerator = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
    ) else { return }
    for case let item as URL in enumerator {
      let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey])
      guard values?.isSymbolicLink != true else { continue }
      applyProtection(to: item)
      applyBackupExclusion(to: item)
    }
  }

  static func applyProtection(to url: URL, type: FileProtectionType = .complete) {
    #if os(iOS)
    try? FileManager.default.setAttributes([.protectionKey: type], ofItemAtPath: url.path)
    #endif
  }

  static func applyBackupExclusion(to url: URL) {
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = url
    try? target.setResourceValues(values)
  }
}
