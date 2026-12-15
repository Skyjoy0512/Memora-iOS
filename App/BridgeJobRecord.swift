import Foundation

/// Durable metadata for one Bridge job. It stores no prompt or answer text:
/// the Bridge remains the owner of the running job and its bounded result.
struct BridgeJobRecord: Codable, Hashable, Sendable {
  var requestKey: String
  var jobID: String
  var baseURL: String
  var modelID: String
  var state: BridgeJobState
  var updatedAt: Date
  /// New jobs write version 2; a record from the first request-key scheme has
  /// no value and is reconciled as a legacy job instead of being mistaken for
  /// current work.
  var schemaVersion: Int? = nil
  var operationID: String? = nil
  var cancelReason: BridgeCancelReason? = nil

  @discardableResult
  mutating func transition(to next: BridgeJobState, reason: BridgeCancelReason? = nil,
                           at date: Date = .now) -> Bool {
    guard BridgeJobLifecycle.allows(state, to: next) else { return false }
    state = next
    if let reason {
      cancelReason = reason
    } else if next == .queued || next == .running || next == .reconnecting
      || next == .completed || next == .failed || next == .cancelled {
      cancelReason = nil
    }
    updatedAt = date
    return true
  }
}
