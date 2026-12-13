#if DEBUG
import Foundation

/// Internal screenshot hook. It is compiled only in DEBUG and is driven by an
/// environment variable, so a normal launch and Release builds never see it.
enum DebugUIPreview {
  static var requested: String? {
    ProcessInfo.processInfo.environment["MEMORA_UI_PREVIEW"]
  }

  static func isRequested(_ name: String) -> Bool {
    requested == name
  }

  static var splashTime: TimeInterval? {
    guard let raw = ProcessInfo.processInfo.environment["MEMORA_SPLASH_TIME"] else { return nil }
    return TimeInterval(raw)
  }
}
#endif
