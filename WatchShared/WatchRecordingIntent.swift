import AppIntents
import Foundation

protocol WatchRecordingIntentHandling: AnyObject, Sendable {
  @MainActor func handleQuickRecordIntent()
}

enum WatchRecordTarget: String, AppEnum {
  case record

  static var typeDisplayRepresentation = TypeDisplayRepresentation("録音")
  static var caseDisplayRepresentations: [WatchRecordTarget: DisplayRepresentation] = [
    .record: DisplayRepresentation(title: "録音"),
  ]
}

/// Control Center / Smart Stack / Action Button action. The system opens the
/// app to perform this intent; the app then shows the recording screen if a
/// recording is already running, or starts one otherwise.
struct StartWatchRecordingIntent: OpenIntent {
  static let title: LocalizedStringResource = "録音を始める"

  @Parameter(title: "操作")
  var target: WatchRecordTarget

  @Dependency
  var handler: any WatchRecordingIntentHandling

  init() {
    target = .record
  }

  func perform() async throws -> some IntentResult {
    await handler.handleQuickRecordIntent()
    return .result()
  }
}
