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
    try applyTree(url, type: .complete)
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
    try applyProtection(to: url, type: type)
    try excludeFromBackup(url)
    guard let enumerator = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: [.isSymbolicLinkKey]
    ) else { return }
    for case let item as URL in enumerator {
      let values = try? item.resourceValues(forKeys: [.isSymbolicLinkKey])
      guard values?.isSymbolicLink != true else { continue }
      try applyProtection(to: item, type: type)
      try excludeFromBackup(item)
    }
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
