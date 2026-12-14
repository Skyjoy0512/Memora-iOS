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
                                 state: "running", updatedAt: Date.now)
    jobs.save(active)
    precondition(jobs.record(for: "request-1")?.jobID == active.jobID)

    // New process/store instance recovers the job identifier from SQLite.
    let reopenedStore = LocalStore(fileURL: url)
    try reopenedStore.prepare()
    let reopened = BridgeJobStore(store: reopenedStore)
    let restored = reopened.record(for: "request-1")
    precondition(restored?.jobID == active.jobID)
    precondition(restored?.state == "running")
    precondition(restored?.baseURL == active.baseURL)

    // Updating state keeps one row per request key.
    var completed = active
    completed.state = "completed"
    completed.updatedAt = .now
    reopened.save(completed)
    precondition(reopened.records().count == 1)
    precondition(reopened.record(for: "request-1")?.state == "completed")

    // A cancelled request can be removed so the next run can create a new job.
    reopened.remove(requestKey: "request-1")
    precondition(reopened.record(for: "request-1") == nil)

    // Terminal records older than the retention window are pruned; active
    // records are kept.
    let old = Date.now.addingTimeInterval(-8 * 86_400)
    reopened.save(BridgeJobRecord(requestKey: "old-done", jobID: "22222222-2222-4222-8222-222222222222",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: "completed", updatedAt: old))
    reopened.save(BridgeJobRecord(requestKey: "old-pending", jobID: "33333333-3333-4333-8333-333333333333",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: "cancelRequested", updatedAt: old))
    reopened.save(BridgeJobRecord(requestKey: "new-done", jobID: "44444444-4444-4444-8444-444444444444",
                                  baseURL: "https://bridge.example:8765/v1", modelID: "codex",
                                  state: "completed", updatedAt: .now))
    precondition(reopened.record(for: "old-done") == nil)
    precondition(reopened.record(for: "old-pending")?.jobID == "33333333-3333-4333-8333-333333333333")
    precondition(reopened.record(for: "new-done")?.jobID == "44444444-4444-4444-8444-444444444444")

    print("BridgeJobStoreChecks: passed (SQLite persistence across reopen, single row per request key, removal and terminal expiry)")
  }
}
