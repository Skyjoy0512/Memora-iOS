import Foundation

/// Presentation tokens intentionally do not depend on the app's appearance or
/// glass. The colours are the app's folder colours, so a deck looks like the
/// note it came from: one deep colour carries the point, light ones hold it.
enum PresentationTheme {
  static let white = "FFFFFF"
  static let ink = "1A1A1A"
  /// The deep earth of the app. Covers, and the one bar or step that matters.
  static let accent = "33261B"
  /// A value that goes the other way.
  static let contrast = "9E5037"
  static let secondary = "565656"
  static let pale = "F4F1EB"
  static let rule = "D9D5CE"
  static let sky = "B9D1E2"
  static let sand = "DDD2BE"
  static let leaf = "C9D3A4"
  static let font = "Hiragino Sans"
  static let series = [accent, "86AAC2", "93A353", "C08F81"]
  /// Light surfaces a company's template draws as a tint of its own colour.
  static let tints: Set<String> = [rule, sky, sand, leaf]
}
