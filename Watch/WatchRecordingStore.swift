import Foundation

struct WatchRecordingPart: Codable, Hashable, Identifiable, Sendable {
  var index: Int
  var startedAt: Date
  var duration: TimeInterval
  var fileName: String
  var deliveredAt: Date? = nil
  var isReadable: Bool = true

  var id: Int { index }

  enum CodingKeys: String, CodingKey {
    case index, startedAt, duration, fileName, deliveredAt, isReadable
  }

  init(
    index: Int,
    startedAt: Date,
    duration: TimeInterval,
    fileName: String,
    deliveredAt: Date? = nil,
    isReadable: Bool = true
  ) {
    self.index = index
    self.startedAt = startedAt
    self.duration = duration
    self.fileName = fileName
    self.deliveredAt = deliveredAt
    self.isReadable = isReadable
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    index = try container.decode(Int.self, forKey: .index)
    startedAt = try container.decode(Date.self, forKey: .startedAt)
    duration = try container.decode(TimeInterval.self, forKey: .duration)
    fileName = try container.decode(String.self, forKey: .fileName)
    deliveredAt = try container.decodeIfPresent(Date.self, forKey: .deliveredAt)
    isReadable = try container.decodeIfPresent(Bool.self, forKey: .isReadable) ?? true
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(index, forKey: .index)
    try container.encode(startedAt, forKey: .startedAt)
    try container.encode(duration, forKey: .duration)
    try container.encode(fileName, forKey: .fileName)
    try container.encodeIfPresent(deliveredAt, forKey: .deliveredAt)
    try container.encode(isReadable, forKey: .isReadable)
  }
}

struct WatchRecording: Codable, Hashable, Identifiable, Sendable {
  var id: UUID
  var startedAt: Date
  var title: String
  var parts: [WatchRecordingPart]
  var isComplete: Bool
  var savedOnWatchAt: Date?
  var savedOnPhoneAt: Date?

  var totalDuration: TimeInterval {
    parts.reduce(0) { $0 + $1.duration }
  }
}

/// Keeps the Watch recordings on disk until the iPhone confirms that the note
/// was saved. Audio lives in one folder per recording; metadata lives in
/// `index.json` beside those folders.
final class WatchRecordingStore {
  enum StoreError: Error { case injectedSaveFailure }

  let root: URL
  private(set) var recordings: [WatchRecording] = []
  private let indexURL: URL
  private var shouldRewriteIndex = false
  /// Test seam for exercising save failure and retry paths.
  var failNextSave = false

  init(root customRoot: URL? = nil) {
    if let customRoot {
      root = customRoot
    } else {
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
      root = base.appendingPathComponent("WatchRecordings", isDirectory: true)
    }
    indexURL = root.appendingPathComponent("index.json")
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    excludeFromBackup()
    load()
    recoverUnlistedAudio()
  }

  func directory(for id: UUID) -> URL {
    let url = root.appendingPathComponent(id.uuidString, isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  func audioURL(recordingID: UUID, fileName: String) -> URL {
    directory(for: recordingID).appendingPathComponent(fileName)
  }

  func recording(id: UUID) -> WatchRecording? {
    recordings.first { $0.id == id }
  }

  func add(_ recording: WatchRecording) throws {
    let previous = recordings
    recordings.removeAll { $0.id == recording.id }
    recordings.append(recording)
    sort()
    do {
      try save()
    } catch {
      recordings = previous
      throw error
    }
  }

  func update(_ recording: WatchRecording) throws {
    let previous = recordings
    if let index = recordings.firstIndex(where: { $0.id == recording.id }) {
      recordings[index] = recording
    } else {
      recordings.append(recording)
    }
    sort()
    do {
      try save()
    } catch {
      recordings = previous
      throw error
    }
  }

  /// Removes an empty recording only. A folder with any audio file is kept so
  /// a playable part can never be deleted through metadata cleanup.
  @discardableResult
  func remove(id: UUID) throws -> Bool {
    let folder = root.appendingPathComponent(id.uuidString, isDirectory: true)
    guard !containsAudioFiles(in: folder) else { return false }
    recordings.removeAll { $0.id == id }
    try? FileManager.default.removeItem(at: folder)
    try save()
    return true
  }

  /// Removes the readable audio after the iPhone has the note. Unreadable
  /// parts stay on the Watch, and any unlisted audio also prevents folder
  /// removal.
  func deleteAudio(for recording: WatchRecording) {
    let folder = root.appendingPathComponent(recording.id.uuidString, isDirectory: true)
    for part in recording.parts where part.isReadable {
      try? FileManager.default.removeItem(at: folder.appendingPathComponent(part.fileName))
    }
    guard !recording.parts.contains(where: { !$0.isReadable }) else { return }
    let remaining = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    if remaining.isEmpty {
      try? FileManager.default.removeItem(at: folder)
    }
  }

  func deleteAudio(for id: UUID) {
    guard let recording = recording(id: id) else { return }
    deleteAudio(for: recording)
  }

  func save() throws {
    if failNextSave {
      failNextSave = false
      throw StoreError.injectedSaveFailure
    }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let data = try JSONEncoder().encode(recordings)
    try data.write(to: indexURL, options: [.atomic])
    shouldRewriteIndex = false
  }

  private func excludeFromBackup() {
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var target = root
    try? target.setResourceValues(values)
  }

  private func load() {
    guard FileManager.default.fileExists(atPath: indexURL.path) else {
      recordings = []
      shouldRewriteIndex = true
      return
    }
    do {
      let data = try Data(contentsOf: indexURL)
      recordings = try JSONDecoder().decode([WatchRecording].self, from: data)
      sort()
    } catch {
      quarantineUnreadableIndex()
      recordings = []
      shouldRewriteIndex = true
    }
  }

  private func quarantineUnreadableIndex() {
    let stamp = Int(Date().timeIntervalSince1970)
    var backup = root.appendingPathComponent("index.unreadable-\(stamp).json")
    if FileManager.default.fileExists(atPath: backup.path) {
      backup = root.appendingPathComponent("index.unreadable-\(stamp)-\(UUID().uuidString).json")
    }
    do {
      try FileManager.default.moveItem(at: indexURL, to: backup)
    } catch {
      try? FileManager.default.copyItem(at: indexURL, to: backup)
    }
  }

  private func recoverUnlistedAudio() {
    let manager = FileManager.default
    guard let entries = try? manager.contentsOfDirectory(
      at: root,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: [.skipsHiddenFiles]
    ) else {
      if shouldRewriteIndex { try? save() }
      return
    }
    var changed = shouldRewriteIndex
    for entry in entries {
      guard let id = UUID(uuidString: entry.lastPathComponent) else { continue }
      guard let files = try? manager.contentsOfDirectory(at: entry, includingPropertiesForKeys: nil) else { continue }
      let audioFiles = files
        .filter { WatchAudioFile.isAudioFile($0) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
      guard !audioFiles.isEmpty else { continue }

      if let index = recordings.firstIndex(where: { $0.id == id }) {
        var recording = recordings[index]
        let existingNames = Set(recording.parts.map(\.fileName))
        var maxIndex = recording.parts.map(\.index).max() ?? -1
        var added = false
        for file in audioFiles where !existingNames.contains(file.lastPathComponent) {
          let measured = WatchAudioFile.duration(at: file)
          let parsed = partIndex(from: file.lastPathComponent)
          let indexValue: Int
          if let parsed, !recording.parts.contains(where: { $0.index == parsed }) {
            indexValue = parsed
          } else {
            indexValue = maxIndex + 1
          }
          maxIndex = max(maxIndex, indexValue)
          recording.parts.append(WatchRecordingPart(
            index: indexValue,
            startedAt: WatchAudioFile.creationDate(of: file),
            duration: measured ?? 0,
            fileName: file.lastPathComponent,
            isReadable: measured != nil
          ))
          added = true
        }
        if added {
          recording.parts.sort { $0.index < $1.index }
          recordings[index] = recording
          changed = true
        }
      } else {
        var parts: [WatchRecordingPart] = []
        var nextIndex = 0
        for file in audioFiles {
          let measured = WatchAudioFile.duration(at: file)
          let parsed = partIndex(from: file.lastPathComponent)
          let indexValue: Int
          if let parsed, !parts.contains(where: { $0.index == parsed }) {
            indexValue = parsed
          } else {
            indexValue = nextIndex
          }
          nextIndex = max(nextIndex, indexValue + 1)
          parts.append(WatchRecordingPart(
            index: indexValue,
            startedAt: WatchAudioFile.creationDate(of: file),
            duration: measured ?? 0,
            fileName: file.lastPathComponent,
            isReadable: measured != nil
          ))
        }
        guard !parts.isEmpty else { continue }
        parts.sort { $0.index < $1.index }
        let started = parts.map(\.startedAt).min() ?? Date()
        recordings.append(WatchRecording(
          id: id,
          startedAt: started,
          title: "Apple Watchの録音",
          parts: parts,
          isComplete: false,
          savedOnWatchAt: nil,
          savedOnPhoneAt: nil
        ))
        changed = true
      }
    }
    sort()
    if changed { try? save() }
  }

  private func partIndex(from fileName: String) -> Int? {
    let base = (fileName as NSString).deletingPathExtension
    guard base.hasPrefix("part-") else { return nil }
    return Int(base.dropFirst("part-".count))
  }

  private func containsAudioFiles(in folder: URL) -> Bool {
    guard let files = try? FileManager.default.contentsOfDirectory(
      at: folder,
      includingPropertiesForKeys: nil,
      options: [.skipsHiddenFiles]
    ) else { return false }
    return files.contains { WatchAudioFile.isAudioFile($0) }
  }

  private func sort() {
    recordings.sort { $0.startedAt > $1.startedAt }
  }
}
