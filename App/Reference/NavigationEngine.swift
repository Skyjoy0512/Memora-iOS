#if DEBUG
import Foundation

/// Development-only choice between the public-API bar and the upstream engine.
enum NavigationEngine: String, CaseIterable, Identifiable {
  case production
  case reference

  var id: Self { self }

  var title: String {
    switch self {
    case .production: "Production (公開API)"
    case .reference: "Upstream Reference"
    }
  }

  var detail: String {
    switch self {
    case .production: "RootTabGlassOverlay / RootTabTouchSurface"
    case .reference: "sunniekapar/tabs 51fb191 の UISegmentedControl"
    }
  }

  static let defaultsKey = "memora.development.navigationEngine"
}
#endif
