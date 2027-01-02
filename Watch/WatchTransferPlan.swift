import Foundation

struct WatchTransferPlanItem: Equatable, Sendable {
  let url: URL
  let metadata: WatchFileMetadata
  let sourcePartIndex: Int
  let deliveredAt: Date?
}

/// Maps the Watch's local part indexes onto the contiguous wire indexes the
/// iPhone expects. Unreadable or missing parts are never sent, so a skipped
/// local index cannot leave the iPhone waiting forever.
enum WatchTransferPlan {
  static func sendableParts(
    for recording: WatchRecording,
    directory: URL,
    fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
  ) -> [WatchRecordingPart] {
    recording.parts
      .filter(\.isReadable)
      .sorted { $0.index < $1.index }
      .filter { fileExists(directory.appendingPathComponent($0.fileName)) }
  }

  static func items(
    for recording: WatchRecording,
    directory: URL,
    fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
  ) -> [WatchTransferPlanItem] {
    guard recording.isComplete, recording.savedOnPhoneAt == nil else { return [] }
    let parts = sendableParts(for: recording, directory: directory, fileExists: fileExists)
    let count = parts.count
    guard count > 0 else { return [] }
    return parts.enumerated().map { position, part in
      let url = directory.appendingPathComponent(part.fileName)
      let metadata = WatchFileMetadata(
        recordingID: recording.id,
        partIndex: position,
        partCount: count,
        isFinal: position == count - 1,
        recordingStartedAt: recording.startedAt,
        partStartedAt: part.startedAt,
        duration: part.duration,
        title: recording.title
      )
      return WatchTransferPlanItem(
        url: url,
        metadata: metadata,
        sourcePartIndex: part.index,
        deliveredAt: part.deliveredAt
      )
    }
  }

  static func sourcePartIndex(
    forWireIndex wireIndex: Int,
    in recording: WatchRecording,
    directory: URL,
    fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
  ) -> Int? {
    let parts = sendableParts(for: recording, directory: directory, fileExists: fileExists)
    guard wireIndex >= 0, wireIndex < parts.count else { return nil }
    return parts[wireIndex].index
  }
}
