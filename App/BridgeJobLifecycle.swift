import Foundation

/// Pure transition and cleanup rules for Bridge jobs, kept separate from the
/// networking loop so the host checks can cover every state.
enum BridgeJobLifecycle {
  static func allows(_ from: BridgeJobState, to: BridgeJobState) -> Bool {
    if from == to { return true }
    switch from {
    case .queued:
      return [.running, .suspended, .reconnecting, .cancelRequested, .cancelled, .failed, .expired].contains(to)
    case .running:
      return [.completed, .failed, .suspended, .reconnecting, .cancelRequested, .cancelled, .expired].contains(to)
    case .suspended:
      return [.queued, .running, .reconnecting, .cancelRequested, .cancelled, .failed, .expired].contains(to)
    case .reconnecting:
      return [.queued, .running, .suspended, .completed, .failed, .cancelRequested, .cancelled, .expired].contains(to)
    case .cancelRequested:
      return [.cancelled, .failed, .expired].contains(to)
    case .completed, .failed, .cancelled, .expired:
      return false
    }
  }

  static func isLegacy(_ record: BridgeJobRecord) -> Bool {
    record.schemaVersion == nil
  }

  /// Cancel-requested and timed-out records are local cleanup work; a legacy
  /// v1-keyed record has no v2 identity to resume and is cleaned for its base
  /// URL once connectivity permits.
  static func needsCleanup(_ record: BridgeJobRecord, baseURL: String) -> Bool {
    guard record.baseURL == baseURL else { return false }
    return record.state == .cancelRequested || record.state == .expired
  }
}
