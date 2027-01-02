import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Keeps the screen awake only while a backup export or restore is running.
/// The previous idle-timer setting is restored on success, failure or
/// cancellation, including when work overlaps.
@MainActor
enum BackupIdleTimer {
  #if MEMORA_HOST_CHECKS
  nonisolated(unsafe) static var isIdleTimerDisabledOverride: Bool?
  #endif
  private static var activeCount = 0
  private static var previousValue = false

  static var isIdleTimerDisabled: Bool {
    get {
      #if MEMORA_HOST_CHECKS
      if let isIdleTimerDisabledOverride { return isIdleTimerDisabledOverride }
      #endif
      #if canImport(UIKit)
      return UIApplication.shared.isIdleTimerDisabled
      #else
      return false
      #endif
    }
    set {
      #if MEMORA_HOST_CHECKS
      if isIdleTimerDisabledOverride != nil {
        isIdleTimerDisabledOverride = newValue
        return
      }
      #endif
      #if canImport(UIKit)
      UIApplication.shared.isIdleTimerDisabled = newValue
      #endif
    }
  }

  static func run<T>(_ body: () async throws -> T) async rethrows -> T {
    if activeCount == 0 {
      previousValue = isIdleTimerDisabled
      isIdleTimerDisabled = true
    }
    activeCount += 1
    defer {
      activeCount -= 1
      if activeCount == 0 {
        isIdleTimerDisabled = previousValue
      }
    }
    return try await body()
  }

  #if MEMORA_HOST_CHECKS
  static func resetForChecks() {
    activeCount = 0
    previousValue = false
    isIdleTimerDisabledOverride = nil
  }
  #endif
}
