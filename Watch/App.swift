import AppIntents
import SwiftUI

@main
struct MemoraWatchApp: App {
  init() {
    AppDependencyManager.shared.add(
      dependency: WatchQuickRecordIntentHandler.shared as any WatchRecordingIntentHandling
    )
  }

  var body: some Scene {
    WindowGroup {
      WatchRootView()
    }
  }
}
