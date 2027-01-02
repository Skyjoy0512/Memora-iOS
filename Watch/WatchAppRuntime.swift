import AppIntents
import Foundation

@MainActor
final class WatchAppRuntime {
  static let shared = WatchAppRuntime()
  let model = WatchAppModel()
  private init() {}
}

final class WatchQuickRecordIntentHandler: WatchRecordingIntentHandling, @unchecked Sendable {
  static let shared = WatchQuickRecordIntentHandler()
  private init() {}

  @MainActor
  func handleQuickRecordIntent() {
    WatchAppRuntime.shared.model.handleQuickRecordIntent()
  }
}
