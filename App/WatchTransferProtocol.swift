import Foundation

/// Keys and value shape shared by the Watch sender and the iPhone receiver.
enum WatchTransferKeys {
  static let type = "type"
  static let file = "file"
  static let savedAck = "savedAck"
  static let recordingID = "recordingID"
  static let partIndex = "partIndex"
  static let partCount = "partCount"
  static let isFinal = "isFinal"
  static let recordingStartedAt = "recordingStartedAt"
  static let partStartedAt = "partStartedAt"
  static let duration = "duration"
  static let title = "title"
}

/// Metadata attached to each audio part sent with `WCSession.transferFile`.
struct WatchFileMetadata: Codable, Equatable, Sendable {
  var recordingID: UUID
  var partIndex: Int
  var partCount: Int
  var isFinal: Bool
  var recordingStartedAt: Date
  var partStartedAt: Date
  var duration: TimeInterval
  var title: String

  init(
    recordingID: UUID,
    partIndex: Int,
    partCount: Int,
    isFinal: Bool,
    recordingStartedAt: Date,
    partStartedAt: Date,
    duration: TimeInterval,
    title: String = "Apple Watchの録音"
  ) {
    self.recordingID = recordingID
    self.partIndex = partIndex
    self.partCount = partCount
    self.isFinal = isFinal
    self.recordingStartedAt = recordingStartedAt
    self.partStartedAt = partStartedAt
    self.duration = duration
    self.title = title
  }

  init?(dictionary: [String: Any]) {
    guard let idString = dictionary[WatchTransferKeys.recordingID] as? String,
          let recordingID = UUID(uuidString: idString),
          let partIndex = dictionary[WatchTransferKeys.partIndex] as? Int,
          let partCount = dictionary[WatchTransferKeys.partCount] as? Int,
          let recordingStarted = dictionary[WatchTransferKeys.recordingStartedAt] as? Double,
          let partStarted = dictionary[WatchTransferKeys.partStartedAt] as? Double,
          let duration = dictionary[WatchTransferKeys.duration] as? Double
    else { return nil }
    self.recordingID = recordingID
    self.partIndex = partIndex
    self.partCount = partCount
    self.isFinal = (dictionary[WatchTransferKeys.isFinal] as? Bool) ?? (partIndex == partCount - 1)
    self.recordingStartedAt = Date(timeIntervalSince1970: recordingStarted)
    self.partStartedAt = Date(timeIntervalSince1970: partStarted)
    self.duration = duration
    self.title = (dictionary[WatchTransferKeys.title] as? String) ?? "Apple Watchの録音"
  }

  var dictionary: [String: Any] {
    [
      WatchTransferKeys.type: WatchTransferKeys.file,
      WatchTransferKeys.recordingID: recordingID.uuidString,
      WatchTransferKeys.partIndex: partIndex,
      WatchTransferKeys.partCount: partCount,
      WatchTransferKeys.isFinal: isFinal,
      WatchTransferKeys.recordingStartedAt: recordingStartedAt.timeIntervalSince1970,
      WatchTransferKeys.partStartedAt: partStartedAt.timeIntervalSince1970,
      WatchTransferKeys.duration: duration,
      WatchTransferKeys.title: title,
    ]
  }
}

/// Sent from iPhone to Watch once the recording is saved as a note.
struct WatchSavedAck: Codable, Equatable, Sendable {
  var recordingID: UUID

  var dictionary: [String: Any] {
    [
      WatchTransferKeys.type: WatchTransferKeys.savedAck,
      WatchTransferKeys.recordingID: recordingID.uuidString,
    ]
  }

  init(recordingID: UUID) {
    self.recordingID = recordingID
  }

  init?(dictionary: [String: Any]) {
    guard let type = dictionary[WatchTransferKeys.type] as? String,
          type == WatchTransferKeys.savedAck,
          let idString = dictionary[WatchTransferKeys.recordingID] as? String,
          let recordingID = UUID(uuidString: idString)
    else { return nil }
    self.recordingID = recordingID
  }
}

enum WatchQuickEntry {
  static let urlScheme = "memora-watch"
  static let recordHost = "record"
  static let url = URL(string: "\(urlScheme)://\(recordHost)")!
}
