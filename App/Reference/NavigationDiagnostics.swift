#if DEBUG
import SwiftUI

/// Development-only measurements for the upstream engine. Nothing here is
/// compiled into Release.
@MainActor @Observable
final class NavigationDiagnostics {
  static let shared = NavigationDiagnostics()

  var engine: NavigationEngine = .reference
  var nativeLensDetected = false
  var fallbackActive = true
  var updateLinkActive = false
  var showCount = 0
  var updateUIViewCount = 0
  var iconRenderCount = 0
  var lensLayoutCount = 0
  var lastLensFrame = CGRect.zero

  @ObservationIgnored private var loggedLens = false
  @ObservationIgnored private var loggedFallback = false

  func lens(detected: Bool, frame: CGRect? = nil) {
    lensLayoutCount += 1
    if let frame { lastLensFrame = frame }
    if nativeLensDetected != detected { nativeLensDetected = detected }
    if fallbackActive != !detected { fallbackActive = !detected }
    if detected {
      if !loggedLens {
        loggedLens = true
        print("Memora native lens: detected; upstream 51fb191; fallback inactive")
      }
    } else if !loggedFallback {
      loggedFallback = true
      print("Memora native lens: not detected; Reference fallback active")
    }
  }
}
#endif
