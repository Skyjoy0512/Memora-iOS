import Foundation

/// Temporary plaintext packages, export packages and decrypted backups live in
/// one protected, backup-excluded folder. Every operation removes its own
/// session; anything left by a forced quit is removed on the next launch while
/// sessions still being shared in this process are kept.
enum BackupSecureStorage {
  private static let lock = NSLock()
  nonisolated(unsafe) private static var activeSessions = Set<String>()

  static var root: URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("MemoraBackupWork", isDirectory: true)
  }

  static func cleanupStale() {
    let manager = FileManager.default
    let rootURL = root
    lock.lock()
    let active = activeSessions
    lock.unlock()
    if manager.fileExists(atPath: rootURL.path) {
      let entries = (try? manager.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil)) ?? []
      for entry in entries where !active.contains(entry.standardizedFileURL.path) {
        try? manager.removeItem(at: entry)
      }
      if active.isEmpty { try? manager.removeItem(at: rootURL) }
    }
    // Remove restore staging folders left in the old temporary location by an
    // earlier build after a forced quit. Only this app's own prefixes are touched.
    let temporary = manager.temporaryDirectory
    if let entries = try? manager.contentsOfDirectory(at: temporary, includingPropertiesForKeys: nil) {
      for entry in entries {
        let name = entry.lastPathComponent
        if name.hasPrefix("MemoraRestore-") || name.hasPrefix("MemoraWorkspaceRestore-") {
          try? manager.removeItem(at: entry)
        }
      }
    }
  }

  static func makeSession() throws -> URL {
    let manager = FileManager.default
    let rootURL = root
    do {
      try manager.createDirectory(at: rootURL, withIntermediateDirectories: true)
      applyProtection(to: rootURL)
      applyBackupExclusion(to: rootURL)
      let session = rootURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
      try manager.createDirectory(at: session, withIntermediateDirectories: true)
      applyProtection(to: session)
      applyBackupExclusion(to: session)
      register(session)
      return session
    } catch {
      throw BackupPackage.BackupError.unreadable
    }
  }

  static func makeRetainedSession() throws -> URL {
    try makeSession()
  }

  static func withSession<T>(_ body: (URL) throws -> T) throws -> T {
    let session = try makeSession()
    defer { releaseSession(session) }
    return try body(session)
  }

  static func releaseSession(_ session: URL) {
    unregister(session)
    try? FileManager.default.removeItem(at: session)
  }

  /// Removes an export package and the retained session that contains it, so
  /// the shared file stays present until the sharing sheet finishes with it.
  static func removeExportPackage(_ package: URL) {
    let standardized = package.standardizedFileURL
    try? FileManager.default.removeItem(at: standardized)
    let parent = standardized.deletingLastPathComponent().standardizedFileURL
    let rootPath = root.standardizedFileURL.path + "/"
    if parent.path.hasPrefix(rootPath) {
      releaseSession(parent)
    }
  }

  private static func register(_ session: URL) {
    lock.lock()
    activeSessions.insert(session.standardizedFileURL.path)
    lock.unlock()
  }

  private static func unregister(_ session: URL) {
    lock.lock()
    activeSessions.remove(session.standardizedFileURL.path)
    lock.unlock()
  }

  static func protectTree(at url: URL) {
    guard let enumerator = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
    ) else {
      applyProtection(to: url)
      applyBackupExclusion(to: url)
      return
    }
    var items: [URL] = []
    for case let item as URL in enumerator {
      let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey])
      guard values?.isSymbolicLink != true else { continue }
      items.append(item)
    }
    for item in items.reversed() {
      applyBackupExclusion(to: item)
      applyProtection(to: item)
    }
    applyBackupExclusion(to: url)
    applyProtection(to: url)
  }

  static func applyProtection(to url: URL, type: FileProtectionType = .complete) {
    try? FileManager.default.setAttributes([.protectionKey: type], ofItemAtPath: url.path)
  }

  static func applyBackupExclusion(to url: URL) {
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = url
    try? target.setResourceValues(values)
  }
}
