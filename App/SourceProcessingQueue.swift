import Foundation

/// Serializes bounded OCR/audio work. Waiting transcription is admitted ahead
/// of later photo OCR/source jobs, but a running job is never interrupted.
actor SourceProcessingQueue {
  static let shared = SourceProcessingQueue()

  enum Priority: Int, Sendable, Comparable {
    case normal = 0
    case recordingTranscription = 1

    static func < (lhs: Priority, rhs: Priority) -> Bool { lhs.rawValue < rhs.rawValue }
  }

  private struct Waiter {
    var id: UUID
    var priority: Priority
    var continuation: CheckedContinuation<Void, Error>
  }

  private var isBusy = false
  private var waiters: [Waiter] = []

  func perform<T: Sendable>(priority: Priority = .normal,
                            _ operation: @Sendable () async throws -> T) async throws -> T {
    try await acquire(priority: priority)
    defer { release() }
    try Task.checkCancellation()
    return try await operation()
  }

  private func acquire(priority: Priority) async throws {
    let id = UUID()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        if !isBusy {
          isBusy = true
          continuation.resume()
        } else {
          waiters.append(Waiter(id: id, priority: priority, continuation: continuation))
          if Task.isCancelled, let index = waiters.firstIndex(where: { $0.id == id }) {
            let waiter = waiters.remove(at: index)
            waiter.continuation.resume(throwing: CancellationError())
          }
        }
      }
    } onCancel: {
      Task { await self.cancel(id) }
    }
  }

  private func cancel(_ id: UUID) {
    guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
    let waiter = waiters.remove(at: index)
    waiter.continuation.resume(throwing: CancellationError())
  }

  private func release() {
    guard !waiters.isEmpty else {
      isBusy = false
      return
    }
    // Pick the highest priority waiter; equal priorities stay FIFO. The
    // current operation has already finished, so nothing is preempted.
    var selected = 0
    for index in waiters.indices.dropFirst() where waiters[index].priority > waiters[selected].priority {
      selected = index
    }
    let next = waiters.remove(at: selected)
    next.continuation.resume()
  }
}
