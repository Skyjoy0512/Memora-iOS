import Foundation

/// Why a Bridge operation stopped waiting. The reason decides whether the
/// remote job is unwanted (delete it) or should stay available for resume.
enum BridgeCancelReason: String, Codable, Sendable, CaseIterable {
  case userCancelled
  case backgroundSuspended
  case contextRevoked
  case superseded
  case appTerminated
  case timeout
  case transportFailure

  /// Explicit stops and revoked/superseded work must not keep running on the
  /// Mac. Background suspension and interruption stay resumable.
  var deletesRemoteJob: Bool {
    switch self {
    case .userCancelled, .contextRevoked, .superseded, .timeout:
      true
    case .backgroundSuspended, .appTerminated, .transportFailure:
      false
    }
  }
}
