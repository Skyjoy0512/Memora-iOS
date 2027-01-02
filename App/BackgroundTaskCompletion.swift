import Foundation

/// Guarantees completion runs once, whether the background work finishes
/// normally or the system expires it.
final class BackgroundTaskCompletion: @unchecked Sendable {
  private let lock = NSLock()
  private var completed = false

  func finish(_ success: Bool, complete: (Bool) -> Void) {
    lock.lock()
    if completed {
      lock.unlock()
      return
    }
    completed = true
    lock.unlock()
    complete(success)
  }
}
