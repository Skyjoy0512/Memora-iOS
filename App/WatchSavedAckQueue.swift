import Foundation

/// Persists "saved" acknowledgements that could not be sent while the
/// WatchConnectivity session was inactive, so they survive app termination.
/// All access is serialized on one queue because the main actor and
/// WatchConnectivity callbacks can both enqueue or flush.
final class WatchSavedAckQueue: @unchecked Sendable {
  let fileURL: URL
  private let queue = DispatchQueue(label: "app.memora.watch-saved-ack-queue")
  private var storage: [UUID] = []

  init(fileURL: URL) {
    self.fileURL = fileURL
    queue.sync {
      loadLocked()
    }
  }

  var pendingIDs: [UUID] {
    queue.sync { storage }
  }

  func enqueue(recordingID: UUID) {
    queue.sync {
      guard !storage.contains(recordingID) else { return }
      storage.append(recordingID)
      saveLocked()
    }
  }

  func flush(send: (UUID) -> Void) {
    queue.sync {
      while !storage.isEmpty {
        let id = storage.removeFirst()
        saveLocked()
        send(id)
      }
    }
  }

  private func loadLocked() {
    guard let data = try? Data(contentsOf: fileURL),
          let raw = try? JSONDecoder().decode([String].self, from: data)
    else { return }
    storage = raw.compactMap(UUID.init(uuidString:))
  }

  private func saveLocked() {
    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      let data = try JSONEncoder().encode(storage.map(\.uuidString))
      try data.write(to: fileURL, options: [.atomic])
    } catch {
      // In-memory pending acks still flush during this launch.
    }
  }
}
