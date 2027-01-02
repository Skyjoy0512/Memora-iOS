import Foundation
import CryptoKit

actor ProjectSourceFiles {
  static let shared = ProjectSourceFiles()
  private var root: URL

  init(directory: URL = ProjectSourceFiles.directory) { root = directory }

  static let maximumFileBytes = 50 * 1024 * 1024
  static let maximumStorageBytes = 500 * 1024 * 1024
  static var directory: URL {
    #if MEMORA_HOST_CHECKS
    // Host fixtures must never write into the person's application data.
    guard let override = ProcessInfo.processInfo.environment["MEMORA_WORKSPACE_FILES_DIRECTORY"],
          override.hasPrefix("/") else { preconditionFailure("Host workspace directory is required") }
    return URL(fileURLWithPath: override, isDirectory: true)
    #else
    return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Memora/WorkspaceFiles", isDirectory: true)
    #endif
  }

  struct Receipt: Sendable {
    var reference: String
    var fingerprint: String
  }

  enum Failure: LocalizedError {
    case tooLarge, capacity, invalidFile, noteTooLarge, noteEncodingTooLarge, extractedTextTooLarge
    var errorDescription: String? {
      switch self {
      case .noteTooLarge: "メモは512KB以下にしてください。"
      case .noteEncodingTooLarge: "メモの保存形式が上限を超えています。制御文字を減らすか、内容を分けて保存してください。"
      case .extractedTextTooLarge: "解析結果が本文の保存上限（16MB）を超えています。元のファイルは残っています。"
      case .tooLarge: "ファイルは50MB以下にしてください。"
      case .capacity: "資料の保存容量の上限（500MB）に達しました。"
      case .invalidFile: "このファイルを読み込めませんでした。"
      }
    }
  }

  static func resolve(_ name: String, in folder: URL? = nil) -> URL? {
    // Resolve the existing parent first. Foundation can canonicalize /private/var
    // differently for an existing directory and its not-yet-created child.
    let directory = (folder ?? Self.directory).resolvingSymlinksInPath().standardizedFileURL
    guard !name.isEmpty, name != ".", name != "..", !name.contains("/"),
          !name.contains("\\"), !name.contains("\0") else { return nil }
    let url = directory.appendingPathComponent(name)
    let root = directory.path + "/"
    guard url.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(root) else { return nil }
    return url
  }

  func copy(_ source: URL) throws -> Receipt {
    try copy(source, named: nil)
  }

  func copy(_ source: URL, named reference: String?) throws -> Receipt {
    let accessed = source.startAccessingSecurityScopedResource()
    defer { if accessed { source.stopAccessingSecurityScopedResource() } }
    let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard values.isRegularFile == true, values.isSymbolicLink != true else { throw Failure.invalidFile }
    guard (values.fileSize ?? Int.max) <= Self.maximumFileBytes else { throw Failure.tooLarge }
    try prepareRoot()
    let suffix = source.pathExtension.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    let name = reference ?? (UUID().uuidString + (suffix.isEmpty ? "" : "." + String(suffix.prefix(12))))
    guard let destination = Self.resolve(name, in: root),
          !FileManager.default.fileExists(atPath: destination.path) else { throw Failure.invalidFile }
    let staging = root.appendingPathComponent(".stage-\(name)")
    try Data().write(to: staging, options: .withoutOverwriting)
    defer { try? FileManager.default.removeItem(at: staging) }
    try Self.applyProtection(to: staging)
    let reader = try FileHandle(forReadingFrom: source)
    let writer = try FileHandle(forWritingTo: staging)
    defer { try? reader.close(); try? writer.close() }
    var digest = SHA256()
    var count = 0
    while let bytes = try reader.read(upToCount: 64 * 1024), !bytes.isEmpty {
      try Task.checkCancellation()
      count += bytes.count
      guard count <= Self.maximumFileBytes else { throw Failure.tooLarge }
      digest.update(data: bytes)
      try writer.write(contentsOf: bytes)
    }
    try writer.synchronize()
    try writer.close()
    let total = try occupiedBytes()
    guard total <= Self.maximumStorageBytes else { throw Failure.capacity }
    try FileManager.default.moveItem(at: staging, to: destination)
    try Self.applyProtection(to: destination)
    return Receipt(reference: name, fingerprint: digest.finalize().map { String(format: "%02x", $0) }.joined())
  }

  func write(_ data: Data, extension suffix: String) throws -> String {
    guard data.count <= Self.maximumFileBytes else { throw Failure.tooLarge }
    try prepareRoot()
    guard try occupiedBytes() + data.count <= Self.maximumStorageBytes else { throw Failure.capacity }
    let safeSuffix = suffix.filter { $0.isASCII && $0.isLetter }
    let name = UUID().uuidString + "." + safeSuffix
    guard let url = Self.resolve(name, in: root) else { throw Failure.invalidFile }
    try data.write(to: url, options: .atomic)
    try Self.applyProtection(to: url)
    return name
  }

  private func prepareRoot() throws {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try Self.applyProtection(to: root)
    try Self.excludeFromBackup(root)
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

  func remove(_ names: [String]) {
    for name in Set(names) {
      if let url = Self.resolve(name, in: root) { try? FileManager.default.removeItem(at: url) }
    }
  }

  /// Recovery must keep its journal until every owned file is gone. Ordinary
  /// best-effort removal cannot distinguish a missing file from a failed delete.
  func removePendingCopies(_ names: [String]) -> Bool {
    var succeeded = true
    for name in Set(names) {
      guard let url = Self.resolve(name, in: root) else { succeeded = false; continue }
      do {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { succeeded = false; continue }
        try FileManager.default.removeItem(at: url)
      } catch {
        let error = error as NSError
        if error.domain != NSCocoaErrorDomain ||
          ![NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) { succeeded = false }
      }
    }
    return succeeded
  }

  private func occupiedBytes() throws -> Int {
    try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.fileSizeKey])
      .reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
  }
}
