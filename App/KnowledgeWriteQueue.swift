import Foundation

/// Serialises knowledge writes. A write is planned, committed and published as
/// one turn, so an extraction that started earlier can never land on top of a
/// review that finished later. Callers keep their own results; an operation
/// that fails does not stop the next one.
///
/// The queue never nests: an operation that runs here must not wait for another
/// operation on the same queue.
actor KnowledgeWriteQueue {
  private var tail: Task<Void, Never> = Task {}

  func run<T: Sendable>(_ operation: @escaping @MainActor @Sendable () async -> T) async -> T {
    let previous = tail
    let task = Task { @MainActor in
      await previous.value
      return await operation()
    }
    tail = Task { _ = await task.value }
    return await task.value
  }
}
