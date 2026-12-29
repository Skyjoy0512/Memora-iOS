import Foundation
import Observation

/// What is being drafted right now. The finished drafts are ordinary
/// documents; only this short-lived state lives here.
@MainActor
@Observable
final class TaskDraftCenter {
  static let shared = TaskDraftCenter()

  private(set) var preparing: Set<UUID> = []
  private(set) var failures: [UUID: String] = [:]
  /// Mirrors the stored choice, so the offer disappears as soon as it is answered.
  private(set) var choice = TaskDraftPreferences.choice()
  @ObservationIgnored private var tail: Task<Void, Never>?

  func choose(_ choice: TaskDraftPreferences.Choice) {
    TaskDraftPreferences.setChoice(choice)
    self.choice = choice
  }

  func begin(_ taskID: UUID) { preparing.insert(taskID); failures[taskID] = nil }

  func finish(_ taskID: UUID, failure: String? = nil) {
    preparing.remove(taskID)
    failures[taskID] = failure
  }

  /// One draft at a time, in the order they were asked for.
  func enqueue(_ work: @escaping @MainActor () async -> Void) {
    let previous = tail
    tail = Task { @MainActor in
      await previous?.value
      await work()
    }
  }
}
