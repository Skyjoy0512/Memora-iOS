import Observation

/// Lets the lock screen show the brief unlock moment while the service holds
/// the final unlock for the same short window. Reduce Motion skips it.
@MainActor
@Observable
final class AppUnlockCelebration {
  static let shared = AppUnlockCelebration()

  private(set) var isCelebrating = false
  private(set) var generation = 0

  func begin() {
    generation &+= 1
    isCelebrating = true
  }

  func end() {
    isCelebrating = false
  }
}
