import Foundation

@main
struct BridgeJobLifecycleChecks {
  static func main() {
    // Every named state is covered and terminal states never move again.
    let active: [BridgeJobState] = [.queued, .running, .suspended, .reconnecting, .cancelRequested]
    let terminal: [BridgeJobState] = [.completed, .failed, .cancelled, .expired]
    for state in terminal {
      precondition(state.isTerminal)
      for next in BridgeJobState.allCases {
        precondition(BridgeJobLifecycle.allows(state, to: next) == (state == next))
      }
    }
    for state in active {
      precondition(!state.isTerminal)
      precondition(BridgeJobLifecycle.allows(state, to: state))
    }
    precondition(BridgeJobLifecycle.allows(.queued, to: .running))
    precondition(BridgeJobLifecycle.allows(.running, to: .completed))
    precondition(BridgeJobLifecycle.allows(.running, to: .suspended))
    precondition(!BridgeJobLifecycle.allows(.running, to: .queued))
    precondition(BridgeJobLifecycle.allows(.suspended, to: .reconnecting))
    precondition(BridgeJobLifecycle.allows(.reconnecting, to: .running))
    precondition(BridgeJobLifecycle.allows(.reconnecting, to: .completed))
    precondition(BridgeJobLifecycle.allows(.cancelRequested, to: .cancelled))
    precondition(!BridgeJobLifecycle.allows(.cancelRequested, to: .running))
    precondition(!BridgeJobLifecycle.allows(.cancelRequested, to: .completed))

    // Explicit cancellation deletes unwanted remote work; suspension kinds
    // keep the remote job alive for a safe resume.
    let deleting: Set<BridgeCancelReason> = [.userCancelled, .contextRevoked, .superseded, .timeout]
    for reason in BridgeCancelReason.allCases {
      precondition(reason.deletesRemoteJob == deleting.contains(reason), reason.rawValue)
    }

    // Registry is bounded, expires stale intents, and clears when done.
    let registry = BridgeCancellationRegistry(lifetime: 60, capacity: 2)
    let base = Date(timeIntervalSince1970: 1_800_000_000)
    precondition(registry.reason(for: nil) == nil)
    registry.mark(operationID: "  ", reason: .userCancelled)
    precondition(registry.reason(for: "") == nil)
    registry.mark(operationID: "op-1", reason: .backgroundSuspended, at: base)
    registry.mark(operationID: " op-1 ", reason: .userCancelled, at: base.addingTimeInterval(1))
    precondition(registry.reason(for: "op-1", at: base.addingTimeInterval(2)) == .userCancelled)
    registry.clear(operationID: "op-1")
    precondition(registry.reason(for: "op-1") == nil)
    registry.mark(operationID: "old", reason: .superseded, at: base)
    precondition(registry.reason(for: "old", at: base.addingTimeInterval(61)) == nil)
    registry.mark(operationID: "first", reason: .timeout, at: base)
    registry.mark(operationID: "second", reason: .contextRevoked, at: base.addingTimeInterval(1))
    registry.mark(operationID: "third", reason: .userCancelled, at: base.addingTimeInterval(2))
    precondition(registry.reason(for: "first", at: base.addingTimeInterval(3)) == nil)
    precondition(registry.reason(for: "second", at: base.addingTimeInterval(3)) == .contextRevoked)
    precondition(registry.reason(for: "third", at: base.addingTimeInterval(3)) == .userCancelled)

    // Record transitions update the reason and timestamp and refuse invalid
    // transitions without partial mutation.
    var record = BridgeJobRecord(requestKey: "key", jobID: "job", baseURL: "https://bridge.example/v1",
                                 modelID: "codex", state: .queued, updatedAt: base)
    precondition(BridgeJobLifecycle.isLegacy(record))
    record.schemaVersion = 2
    precondition(!BridgeJobLifecycle.isLegacy(record))
    precondition(record.transition(to: .running, at: base.addingTimeInterval(1)))
    precondition(record.state == .running && record.cancelReason == nil)
    precondition(record.transition(to: .suspended, reason: .backgroundSuspended, at: base.addingTimeInterval(2)))
    precondition(record.state == .suspended && record.cancelReason == .backgroundSuspended)
    precondition(record.transition(to: .reconnecting, at: base.addingTimeInterval(3)))
    precondition(record.state == .reconnecting && record.cancelReason == nil)
    precondition(record.transition(to: .cancelRequested, reason: .superseded, at: base.addingTimeInterval(4)))
    precondition(record.state == .cancelRequested && record.cancelReason == .superseded)
    let before = record
    precondition(!record.transition(to: .completed, at: base.addingTimeInterval(5)))
    precondition(record == before)

    precondition(BridgeJobLifecycle.needsCleanup(record, baseURL: "https://bridge.example/v1"))
    precondition(!BridgeJobLifecycle.needsCleanup(record, baseURL: "https://other.example/v1"))
    var expired = record
    expired.state = .expired
    precondition(BridgeJobLifecycle.needsCleanup(expired, baseURL: "https://bridge.example/v1"))
    var running = record
    running.state = .running
    precondition(!BridgeJobLifecycle.needsCleanup(running, baseURL: "https://bridge.example/v1"))

    print("BridgeJobLifecycleChecks: passed (all 9 states, transition guards, terminal lock, explicit cancel policy, bounded registry, legacy and cleanup predicates)")
  }
}
