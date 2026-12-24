import Foundation

/// Destinations inside the Settings sheet so Home can open a leaf screen
/// directly without landing on the Settings root first.
enum SettingsRoute: Hashable {
  case category(SettingsCategory)
  case backup
}
