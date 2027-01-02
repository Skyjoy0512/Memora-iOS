import AppIntents
import SwiftUI

@main
struct MemoraWatchApp: App {
  init() {
    AppDependencyManager.shared.add(dependency: WatchQuickRecordIntentHandler.shared)
  }

  var body: some Scene {
    WindowGroup {
      WatchRootView()
    }
  }
}
