import Foundation

/// File protection and backup exclusion shared by the app and Share Extension.
/// Draft writes use completeUnlessOpen so a lock during a share cannot corrupt
/// the file; publishing promotes the request and its files to complete.
enum ShareInboxProtection {
  static func beginWriting(_ url: URL) throws {
    let manager = FileManager.default
    try manager.createDirectory(at: url, withIntermediateDirectories: true)
    try applyProtection(to: url, type: .completeUnlessOpen)
    try excludeFromBackup(url)
  }

  static func protectWhileWriting(_ url: URL) throws {
    try applyProtection(to: url, type: .completeUnlessOpen)
    try excludeFromBackup(url)
  }

  static func finishWriting(_ url: URL) throws {
    #if DEBUG
    if failFinishWritingForTesting {
      failFinishWritingForTesting = false
      throw CocoaError(.fileWriteUnknown)
    }
    #endif
    try applyTree(url, type: .complete)
  }

  #if DEBUG
  nonisolated(unsafe) static var failFinishWritingForTesting = false
  #endif

  static let pendingRetryName = ".protection-pending"

  static func markPendingRetry(_ root: URL) {
    let file = root.appendingPathComponent(pendingRetryName)
    try? Data("1".utf8).write(to: file, options: .atomic)
    try? protectWhileWriting(file)
  }

  static func hasPendingRetry(_ root: URL) -> Bool {
    FileManager.default.fileExists(atPath: root.appendingPathComponent(pendingRetryName).path)
  }

  static func clearPendingRetry(_ root: URL) {
    try? FileManager.default.removeItem(at: root.appendingPathComponent(pendingRetryName))
  }

  /// Applies the final protection to a folder and everything already inside.
  /// Returns false without deleting anything so the caller can retry later.
  static func applyExisting(_ url: URL) -> Bool {
    let manager = FileManager.default
    var isDirectory: ObjCBool = false
    guard manager.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return true }
    guard isDirectory.boolValue else { return false }
    do {
      try applyTree(url, type: .complete)
      return true
    } catch {
      return false
    }
  }

  private static func applyTree(_ url: URL, type: FileProtectionType) throws {
    // Children first: once a directory is complete-protected, changing its
    // existing children can be refused on the host.
    guard let enumerator = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: [.isSymbolicLinkKey]
    ) else {
      try applyProtection(to: url, type: type)
      try excludeFromBackup(url)
      return
    }
    var items: [URL] = []
    for case let item as URL in enumerator {
      let values = try? item.resourceValues(forKeys: [.isSymbolicLinkKey])
      guard values?.isSymbolicLink != true else { continue }
      items.append(item)
    }
    for item in items.reversed() {
      try excludeFromBackup(item)
      try applyProtection(to: item, type: type)
    }
    try excludeFromBackup(url)
    try applyProtection(to: url, type: type)
  }

  private static func applyProtection(to url: URL, type: FileProtectionType) throws {
    try FileManager.default.setAttributes([.protectionKey: type], ofItemAtPath: url.path)
  }

  private static func excludeFromBackup(_ url: URL) throws {
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = url
    try target.setResourceValues(values)
  }
}
