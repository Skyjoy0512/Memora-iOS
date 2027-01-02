import Foundation

/// Persists "saved" acknowledgements that could not be sent while the
/// WatchConnectivity session was inactive, so they survive app termination.
final class WatchSavedAckQueue {
  let fileURL: URL
  private(set) var pendingIDs: [UUID] = []

  init(fileURL: URL) {
    self.fileURL = fileURL
    load()
  }

  func enqueue(recordingID: UUID) {
    guard !pendingIDs.contains(recordingID) else { return }
    pendingIDs.append(recordingID)
    save()
  }

  func flush(send: (UUID) -> Void) {
    while !pendingIDs.isEmpty {
      let id = pendingIDs.removeFirst()
      send(id)
      save()
    }
  }

  private func load() {
    guard let data = try? Data(contentsOf: fileURL),
          let raw = try? JSONDecoder().decode([String].self, from: data)
    else { return }
    pendingIDs = raw.compactMap(UUID.init(uuidString:))
  }

  private func save() {
    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      let data = try JSONEncoder().encode(pendingIDs.map(\.uuidString))
      try data.write(to: fileURL, options: [.atomic])
    } catch {
      // In-memory pending acks still flush during this launch.
    }
  }
}
