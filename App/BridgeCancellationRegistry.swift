import Foundation

/// Carries a caller's explicit cancellation intent to the Bridge runner by
/// operation identity, instead of guessing from UIApplication state. Entries
/// expire and are capped so a cancellation before a request starts cannot
/// accumulate forever.
final class BridgeCancellationRegistry: @unchecked Sendable {
  static let shared = BridgeCancellationRegistry()
  private struct Entry {
    var reason: BridgeCancelReason
    var createdAt: Date
  }

  private let lock = NSLock()
  private let lifetime: TimeInterval
  private let capacity: Int
  private var entries: [String: Entry] = [:]

  init(lifetime: TimeInterval = 3_600, capacity: Int = 256) {
    self.lifetime = lifetime
    self.capacity = max(1, capacity)
  }

  func mark(operationID: String?, reason: BridgeCancelReason, at date: Date = .now) {
    guard let key = normalized(operationID) else { return }
    lock.lock()
    defer { lock.unlock() }
    pruneLocked(at: date)
    entries[key] = Entry(reason: reason, createdAt: date)
    if entries.count > capacity,
       let oldest = entries.min(by: { $0.value.createdAt < $1.value.createdAt })?.key {
      entries.removeValue(forKey: oldest)
    }
  }

  func reason(for operationID: String?, at date: Date = .now) -> BridgeCancelReason? {
    guard let key = normalized(operationID) else { return nil }
    lock.lock()
    defer { lock.unlock() }
    pruneLocked(at: date)
    return entries[key]?.reason
  }

  func clear(operationID: String?) {
    guard let key = normalized(operationID) else { return }
    lock.lock()
    entries.removeValue(forKey: key)
    lock.unlock()
  }

  private func normalized(_ value: String?) -> String? {
    guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    return value
  }

  private func pruneLocked(at date: Date) {
    entries = entries.filter { date.timeIntervalSince($0.value.createdAt) < lifetime }
  }
}
