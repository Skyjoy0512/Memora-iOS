import Foundation

@main
struct BridgeJobStoreChecks {
  static func main() throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1])
    let url = root.appendingPathComponent("jobs.sqlite")
    let store = LocalStore(fileURL: url)
    try store.prepare()
    let jobs = BridgeJobStore(store: store)

    let active = BridgeJobRecord(requestKey: "request-1", jobID: "11111111-1111-4111-8111-111111111111",
                                 baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                 state: .running, updatedAt: Date.now)
    var current = active
    current.schemaVersion = 2
    current.operationID = "operation-1"
    jobs.save(current)
    precondition(jobs.record(for: "request-1")?.jobID == current.jobID)

    // New process/store instance recovers the job identifier from SQLite.
    let reopenedStore = LocalStore(fileURL: url)
    try reopenedStore.prepare()
    let reopened = BridgeJobStore(store: reopenedStore)
    let restored = reopened.record(for: "request-1")
    precondition(restored?.jobID == current.jobID)
    precondition(restored?.state == .running)
    precondition(restored?.baseURL == current.baseURL)
    precondition(restored?.schemaVersion == 2)
    precondition(restored?.operationID == "operation-1")

    // A relaunch marks in-flight v2 work suspended with the inferred reason,
    // while a legacy record and a finished job are left to their own paths.
    let relaunch = Date.now.addingTimeInterval(5)
    let legacyURL = root.appendingPathComponent("legacy.sqlite")
    let legacyStore = LocalStore(fileURL: legacyURL)
    try legacyStore.prepare()
    let legacyJobs = BridgeJobStore(store: legacyStore)
    legacyJobs.save(current)
    legacyJobs.save(BridgeJobRecord(requestKey: "legacy-key", jobID: "55555555-5555-4555-8555-555555555555",
                                    baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                    state: .running, updatedAt: Date.now))
    legacyJobs.reconcileAfterRelaunch(at: relaunch)
    let suspended = legacyJobs.record(for: "request-1")
    precondition(suspended?.state == .suspended && suspended?.cancelReason == .appTerminated)
    precondition(suspended?.updatedAt == relaunch)
    precondition(legacyJobs.record(for: "legacy-key")?.state == .running)
    precondition(BridgeJobLifecycle.isLegacy(legacyJobs.record(for: "legacy-key")!))
    let relaunchedAgain = BridgeJobStore(store: LocalStore(fileURL: legacyURL))
    relaunchedAgain.reconcileAfterRelaunch(at: relaunch.addingTimeInterval(10))
    precondition(relaunchedAgain.record(for: "request-1")?.state == .suspended)
    precondition(relaunchedAgain.record(for: "request-1")?.cancelReason == .appTerminated)

    // Updating state keeps one row per request key; terminal state cannot
    // silently return to running.
    var completed = current
    completed.transition(to: .completed, at: relaunch)
    reopened.save(completed)
    precondition(reopened.records().count == 1)
    precondition(reopened.record(for: "request-1")?.state == .completed)
    var terminal = reopened.record(for: "request-1")!
    precondition(!terminal.transition(to: .running))

    // A cancelled request can be removed so the next run can create a new job.
    reopened.remove(requestKey: "request-1")
    precondition(reopened.record(for: "request-1") == nil)

    // Terminal records older than the retention window are pruned; active and
    // pending-cleanup records are kept.
    let old = Date.now.addingTimeInterval(-8 * 86_400)
    reopened.save(BridgeJobRecord(requestKey: "old-done", jobID: "22222222-2222-4222-8222-222222222222",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: .completed, updatedAt: old))
    reopened.save(BridgeJobRecord(requestKey: "old-expired", jobID: "66666666-6666-4666-8666-666666666666",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: .expired, updatedAt: old))
    reopened.save(BridgeJobRecord(requestKey: "old-pending", jobID: "33333333-3333-4333-8333-333333333333",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: .cancelRequested, updatedAt: old))
    reopened.save(BridgeJobRecord(requestKey: "new-done", jobID: "44444444-4444-4444-8444-444444444444",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: .completed, updatedAt: .now))
    precondition(reopened.record(for: "old-done") == nil)
    precondition(reopened.record(for: "old-expired") == nil)
    precondition(reopened.record(for: "old-pending")?.jobID == "33333333-3333-4333-8333-333333333333")
    precondition(reopened.record(for: "new-done")?.jobID == "44444444-4444-4444-8444-444444444444")

    print("BridgeJobStoreChecks: passed (SQLite persistence across reopen, single row per request key, relaunch suspension, legacy boundary, terminal expiry)")
  }
}
