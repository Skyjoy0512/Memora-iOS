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
  static let migrationKey = "memora.development.navigationEngine.migration"
  static let migrationVersion = 1
  /// Debug development starts on the upstream engine. Release has no reference
  /// code and always uses the production bar.
  static let defaultEngine: NavigationEngine = .reference

  /// Older Debug builds stored `production` as their implicit default. Move
  /// that value to Reference once, then keep whatever the person selects.
  static func migrateIfNeeded() {
    let defaults = UserDefaults.standard
    let storedVersion = defaults.integer(forKey: migrationKey)
    let stored = defaults.string(forKey: defaultsKey)
    if storedVersion < migrationVersion {
      if stored == nil || stored == NavigationEngine.production.rawValue {
        defaults.set(defaultEngine.rawValue, forKey: defaultsKey)
      }
      defaults.set(migrationVersion, forKey: migrationKey)
    } else if stored == nil {
      defaults.set(defaultEngine.rawValue, forKey: defaultsKey)
    }
  }
}
#endif
