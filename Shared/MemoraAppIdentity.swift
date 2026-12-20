import Foundation

/// Identifiers that belong to the installed app and its extensions. Widget
/// kinds are part of WidgetKit's persisted registration, so keep them here and
/// change them together with Project.json and the widget extension during a
/// production-identity migration rather than scattering string literals.
enum MemoraAppIdentity {
  /// Development placeholder used only if the running host has no bundle ID.
  static let fallbackBundleIdentifier = "app.bitrig.new.memora"
  static let appGroupFallback = "group.app.bitrig.new.memora"

  private static let widgetKindPrefix = "app.bitrig.memora"

  static let todayWidgetKind = widgetKindPrefix + ".today"
  static let askAIWidgetKind = widgetKindPrefix + ".ask-ai"
  static let projectWidgetKind = widgetKindPrefix + ".project"
  static let captureWidgetKind = widgetKindPrefix + ".capture"
  static let recordControlKind = widgetKindPrefix + ".record-control"

  /// iCloud sharing container derived from the current bundle identifier so a
  /// production bundle-ID change does not leave a stale hard-coded container.
  static var sharingContainerID: String {
    "iCloud." + (Bundle.main.bundleIdentifier ?? fallbackBundleIdentifier)
  }
}
