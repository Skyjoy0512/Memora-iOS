import Foundation

struct WatchRecordingPart: Codable, Hashable, Identifiable, Sendable {
  var index: Int
  var startedAt: Date
  var duration: TimeInterval
  var fileName: String

  var id: Int { index }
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
  let root: URL
  private(set) var recordings: [WatchRecording] = []
  private let indexURL: URL

  init() {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
    root = base.appendingPathComponent("WatchRecordings", isDirectory: true)
    indexURL = root.appendingPathComponent("index.json")
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    load()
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
    recordings.removeAll { $0.id == recording.id }
    recordings.append(recording)
    sort()
    try save()
  }

  func update(_ recording: WatchRecording) throws {
    if let index = recordings.firstIndex(where: { $0.id == recording.id }) {
      recordings[index] = recording
    } else {
      recordings.append(recording)
    }
    sort()
    try save()
  }

  func remove(id: UUID) throws {
    recordings.removeAll { $0.id == id }
    try? FileManager.default.removeItem(at: root.appendingPathComponent(id.uuidString, isDirectory: true))
    try save()
  }

  /// Removes the audio after the iPhone has the note, keeping only the row
  /// that lets the list show "iPhoneに保存済み".
  func deleteAudio(for id: UUID) {
    let folder = root.appendingPathComponent(id.uuidString, isDirectory: true)
    try? FileManager.default.removeItem(at: folder)
  }

  func save() throws {
    let data = try JSONEncoder().encode(recordings)
    try data.write(to: indexURL, options: [.atomic])
  }

  private func load() {
    guard let data = try? Data(contentsOf: indexURL),
          let decoded = try? JSONDecoder().decode([WatchRecording].self, from: data)
    else {
      recordings = []
      return
    }
    recordings = decoded
    sort()
  }

  private func sort() {
    recordings.sort { $0.startedAt > $1.startedAt }
  }
}
