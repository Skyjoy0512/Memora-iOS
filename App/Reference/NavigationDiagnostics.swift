#if DEBUG
import SwiftUI

struct NavigationDiagnosticsSnapshot {
  var nativeLensDetected = false
  var fallbackActive = true
  var updateLinkActive = false
  var showCount = 0
  var updateUIViewCount = 0
  var iconRenderCount = 0
  var lensLayoutCount = 0
  var lastLensFrame = CGRect.zero
}

/// Development-only measurements for the upstream engine. This is deliberately
/// not Observable: updating counters inside UIViewRepresentable.updateUIView
/// must not invalidate the SwiftUI graph that is currently being updated.
@MainActor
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

  private var loggedLens = false
  private var loggedFallback = false

  func lens(detected: Bool, frame: CGRect? = nil) {
    lensLayoutCount += 1
    if let frame { lastLensFrame = frame }
    let changed = nativeLensDetected != detected
    if changed { nativeLensDetected = detected }
    if fallbackActive != !detected { fallbackActive = !detected }
    if detected {
      if !loggedLens {
        loggedLens = true
        print("Memora native lens: detected; upstream 51fb191; fallback inactive")
        persist()
      }
    } else if !loggedFallback {
      loggedFallback = true
      print("Memora native lens: not detected; Reference fallback active")
      persist()
    }
    if changed { persist() }
  }

  func snapshot() -> NavigationDiagnosticsSnapshot {
    NavigationDiagnosticsSnapshot(
      nativeLensDetected: nativeLensDetected,
      fallbackActive: fallbackActive,
      updateLinkActive: updateLinkActive,
      showCount: showCount,
      updateUIViewCount: updateUIViewCount,
      iconRenderCount: iconRenderCount,
      lensLayoutCount: lensLayoutCount,
      lastLensFrame: lastLensFrame
    )
  }

  /// A small Debug-only file makes the diagnostics readable without the
  /// simulator accessibility bridge, which sometimes detaches.
  func persist() {
    let payload: [String: Any] = [
      "engine": engine.rawValue,
      "build": "Debug",
      "upstream": "51fb191",
      "git": Bundle.main.infoDictionary?["MemoraGitCommit"] as? String ?? "not embedded",
      "nativeLensDetected": nativeLensDetected,
      "fallbackActive": fallbackActive,
      "updateLinkActive": updateLinkActive,
      "showCount": showCount,
      "updateUIViewCount": updateUIViewCount,
      "iconRenderCount": iconRenderCount,
      "lensLayoutCount": lensLayoutCount,
      "lastLensFrame": String(describing: lastLensFrame),
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
          let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
    try? data.write(to: library.appendingPathComponent("MemoraNavigationDiagnostics.json"), options: .atomic)
  }
}
#endif
