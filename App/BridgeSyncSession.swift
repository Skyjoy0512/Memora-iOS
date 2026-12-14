import Foundation

/// Metadata for one resumable mirror sync session. It contains no snapshot
/// content, only the identifiers needed to resume after a disconnect or app
/// restart. A changed snapshot digest always starts a new session.
struct BridgeSyncSession: Codable, Hashable, Sendable {
  var syncID: String
  var workspaceID: String
  var baseURL: String
  var snapshotDigest: String
  var policyRevision: Int
  var totalBatches: Int
  var syncedAt: String
  var expiresAt: String
  var sentSequences: [Int]
  var createdAt: Date
}

struct BridgeSyncStartResponse: Decodable, Sendable {
  var syncID: String
  var totalBatches: Int
  var resumed: Bool?
  var receivedSequences: [Int]?
  var missingSequences: [Int]?
  var policyRevision: Int?
}
