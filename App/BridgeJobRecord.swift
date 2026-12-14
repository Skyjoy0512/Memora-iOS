import Foundation

/// Durable metadata for one Bridge job. It stores no prompt or answer text:
/// the Bridge remains the owner of the running job and its bounded result.
struct BridgeJobRecord: Codable, Hashable, Sendable {
  var requestKey: String
  var jobID: String
  var baseURL: String
  var modelID: String
  var state: String
  var updatedAt: Date
}
