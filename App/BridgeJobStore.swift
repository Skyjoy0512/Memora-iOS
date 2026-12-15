import Foundation

/// Stores job identifiers in the app's SQLite document store. Failed writes
/// keep the in-memory copy for this run but never claim durable persistence.
final class BridgeJobStore: @unchecked Sendable {
  static let shared = BridgeJobStore()
  private let lock = NSLock()
  private let store: LocalStore
  private let key = "memora.bridgeJobs.v1"
  private var memory: [String: BridgeJobRecord] = [:]
  private var loaded = false

  init(store: LocalStore = .shared) {
    self.store = store
    try? store.prepare()
  }

  func record(for requestKey: String) -> BridgeJobRecord? {
    lock.lock()
    defer { lock.unlock() }
    loadLocked()
    return memory[requestKey]
  }

  func records() -> [BridgeJobRecord] {
    lock.lock()
    defer { lock.unlock() }
    loadLocked()
    return Array(memory.values)
  }

  func save(_ record: BridgeJobRecord) {
    lock.lock()
    defer { lock.unlock() }
    loadLocked()
    memory[record.requestKey] = record
    pruneLocked()
    persistLocked()
  }

  func remove(requestKey: String) {
    lock.lock()
    defer { lock.unlock() }
    loadLocked()
    guard memory.removeValue(forKey: requestKey) != nil else { return }
    persistLocked()
  }

  /// Called once when a new app process starts. Jobs that were still waiting
  /// in the previous process cannot have a live local task any more; mark them
  /// suspended with the inferred reason so a foreground retry resumes the same
  /// Bridge job. Existing background suspensions keep their own reason.
  func reconcileAfterRelaunch(at date: Date = .now) {
    lock.lock()
    defer { lock.unlock() }
    loadLocked()
    var changed = false
    for key in Array(memory.keys) {
      guard var record = memory[key], !BridgeJobLifecycle.isLegacy(record),
            !record.state.isTerminal, record.state != .suspended,
            record.state != .cancelRequested, record.state != .expired else { continue }
      if record.transition(to: .suspended, reason: .appTerminated, at: date) {
        memory[key] = record
        changed = true
      }
    }
    if changed { persistLocked() }
  }

  private func loadLocked() {
    guard !loaded else { return }
    loaded = true
    guard case .data(let data) = store.readOutcome(key),
          let values = try? JSONDecoder().decode([BridgeJobRecord].self, from: data) else { return }
    memory = Dictionary(uniqueKeysWithValues: values.map { ($0.requestKey, $0) })
  }

  private func pruneLocked() {
    let cutoff = Date.now.addingTimeInterval(-7 * 86_400)
    memory = memory.filter { _, value in
      return !value.state.isTerminal || value.updatedAt > cutoff
    }
    if memory.count > 200 {
      let sorted = memory.values.sorted { $0.updatedAt > $1.updatedAt }
      memory = Dictionary(uniqueKeysWithValues: sorted.prefix(200).map { ($0.requestKey, $0) })
    }
  }

  private func persistLocked() {
    guard let data = try? JSONEncoder().encode(Array(memory.values)) else { return }
    try? store.write(key, data: data)
  }
}
