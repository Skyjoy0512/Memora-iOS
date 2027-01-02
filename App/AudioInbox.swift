import Foundation

enum AudioInbox {
  static var directory: URL {
    #if MEMORA_HOST_CHECKS
    guard let path = ProcessInfo.processInfo.environment["MEMORA_AUDIO_INBOX_DIRECTORY"], path.hasPrefix("/") else {
      preconditionFailure("Host audio Inbox directory is required")
    }
    return URL(fileURLWithPath: path, isDirectory: true)
    #else
    return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Inbox", isDirectory: true)
    #endif
  }

  /// Applies complete protection and backup exclusion to the Inbox and any
  /// files already in it. Nothing is deleted on failure; the caller retries.
  static func protectExisting() -> Bool {
    let manager = FileManager.default
    let folder = directory
    do {
      try manager.createDirectory(at: folder, withIntermediateDirectories: true)
      try applyProtection(to: folder)
      try excludeFromBackup(folder)
      guard let enumerator = manager.enumerator(
        at: folder,
        includingPropertiesForKeys: [.isSymbolicLinkKey]
      ) else { return true }
      for case let item as URL in enumerator {
        let values = try? item.resourceValues(forKeys: [.isSymbolicLinkKey])
        guard values?.isSymbolicLink != true else { continue }
        try applyProtection(to: item)
        try excludeFromBackup(item)
      }
      return true
    } catch {
      return false
    }
  }

  static func protectIncomingFile(_ url: URL) {
    let folder = directory.standardizedFileURL.path
    let path = url.standardizedFileURL.path
    guard path.hasPrefix(folder + "/") else { return }
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try? applyProtection(to: directory)
    try? excludeFromBackup(directory)
    try? applyProtection(to: url)
    try? excludeFromBackup(url)
  }

  private static func applyProtection(to url: URL) throws {
    #if !os(macOS)
    try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
    #endif
  }

  private static func excludeFromBackup(_ url: URL) throws {
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = url
    try target.setResourceValues(values)
  }
}
