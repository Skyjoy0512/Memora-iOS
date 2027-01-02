import Foundation

/// The dedicated inbox for audio sent by the Watch. It is separate from the
/// open-in Inbox so a leftover Watch file never mixes with other imports.
struct WatchAudioInboxStore: Sendable {
  let directory: URL

  func prepare() {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = directory
    try? target.setResourceValues(values)
  }

  func groupDirectory(_ id: UUID) -> URL {
    directory.appendingPathComponent(id.uuidString, isDirectory: true)
  }

  /// Moves one received part into the inbox and writes its metadata beside it.
  /// This runs synchronously inside the WatchConnectivity delegate callback,
  /// before iOS deletes the system-provided file.
  func storeIncomingFile(at sourceURL: URL, metadata: WatchFileMetadata) throws {
    let group = groupDirectory(metadata.recordingID)
    try FileManager.default.createDirectory(at: group, withIntermediateDirectories: true)
    let destination = group.appendingPathComponent(String(format: "part-%03d.m4a", metadata.partIndex))
    if FileManager.default.fileExists(atPath: destination.path) {
      try FileManager.default.removeItem(at: destination)
    }
    try FileManager.default.moveItem(at: sourceURL, to: destination)
    let metadataURL = group.appendingPathComponent(String(format: "part-%03d.json", metadata.partIndex))
    let data = try JSONEncoder().encode(metadata)
    try data.write(to: metadataURL, options: [.atomic])
  }

  func scanGroups() -> [UUID: [WatchInboxPart]] {
    let manager = FileManager.default
    guard let entries = try? manager.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: [.skipsHiddenFiles]
    ) else { return [:] }
    var result: [UUID: [WatchInboxPart]] = [:]
    for entry in entries {
      guard let id = UUID(uuidString: entry.lastPathComponent) else { continue }
      guard let files = try? manager.contentsOfDirectory(at: entry, includingPropertiesForKeys: nil) else { continue }
      var parts: [WatchInboxPart] = []
      for file in files where file.pathExtension == "json" {
        guard let data = try? Data(contentsOf: file),
              let metadata = try? JSONDecoder().decode(WatchFileMetadata.self, from: data)
        else { continue }
        let audio = entry.appendingPathComponent(String(format: "part-%03d.m4a", metadata.partIndex))
        guard manager.fileExists(atPath: audio.path) else { continue }
        parts.append(WatchInboxPart(metadata: metadata, audioURL: audio))
      }
      if !parts.isEmpty {
        result[id] = parts
      }
    }
    return result
  }

  func isComplete(_ parts: [WatchInboxPart]) -> Bool {
    guard let first = parts.first else { return false }
    let count = first.metadata.partCount
    guard count > 0 else { return false }
    let indices = Set(parts.map { $0.metadata.partIndex })
    let hasAll = (0..<count).allSatisfy { indices.contains($0) }
    let hasFinal = parts.contains { $0.metadata.isFinal || $0.metadata.partIndex == count - 1 }
    return hasAll && hasFinal
  }

  func cleanupGroup(_ id: UUID) {
    try? FileManager.default.removeItem(at: groupDirectory(id))
  }
}
