import Foundation

/// Local lifecycle for one Bridge job. The server reports queued, running,
/// completed, failed and cancelled; suspended, reconnecting, cancelRequested
/// and expired describe the app's wait or cleanup state.
enum BridgeJobState: String, Codable, Sendable, CaseIterable {
  case queued
  case running
  case suspended
  case reconnecting
  case completed
  case failed
  case cancelRequested
  case cancelled
  case expired

  var isTerminal: Bool {
    switch self {
    case .completed, .failed, .cancelled, .expired:
      true
    case .queued, .running, .suspended, .reconnecting, .cancelRequested:
      false
    }
  }
}
