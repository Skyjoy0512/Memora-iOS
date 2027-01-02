import Foundation

struct WatchAudioImportState: Codable, Sendable {
  var processedRecordingIDs: [String] = []
  var lastReceivedAt: Date?
  var unreadableRecordingIDs: [String]? = nil
}
