import SwiftUI
import UIKit

/// Paper and ink. Light is slightly warm paper; dark is a soft warm gray, never
/// black. Every surface and text shares that warmth, so no cool gray remains.
/// Red, warning and success remain functional state colours.
enum MemoraPalette {
  static let background = adaptive(light: 0xF9F5F0, dark: 0x2D2B29)
  static let secondaryBackground = adaptive(light: 0xF1ECE5, dark: 0x262422)
  static let card = adaptive(light: 0xFFFDFA, dark: 0x383532)
  static let elevated = adaptive(light: 0xFFFDFA, dark: 0x413D3A)
  static let textPrimary = adaptive(light: 0x1C1A17, dark: 0xF7F4F0)
  static let textSecondary = adaptive(light: 0x69625A, dark: 0xBFB8B0,
    increasedLight: 0x454139, increasedDark: 0xE2DED5)
  static let cardTextSecondary = textSecondary
  static let border = adaptive(light: 0xE2DBD1, dark: 0x4F4B47,
    increasedLight: 0x857F74, increasedDark: 0x918A82)
  /// Transient full-screen scrim used while an export is in progress.
  static let scrim = Color.black.opacity(0.08)
  static let action = textPrimary
  static let actionLabel = adaptive(light: 0xFFFDFA, dark: 0x1C1A17)
  static let selection = adaptive(light: 0xECE5DC, dark: 0x4A4642)
  static let focus = adaptive(light: 0x454139, dark: 0xD0CBC1)
  /// The compact calendar row: a white card with a warm hairline and a quieter
  /// date tile. Kept as tokens so dark mode is derived, not hardcoded.
  static let calendarCardBorder = adaptive(light: 0xE7DFD5, dark: 0x53504B)
  static let calendarTile = adaptive(light: 0xF4EFE8, dark: 0x44403C)
  static let calendarMonth = adaptive(light: 0xE94235, dark: 0xF07A6E)

  static let danger = adaptive(light: 0xA04335, dark: 0xF0A18E)
  static let warning = adaptive(light: 0x805900, dark: 0xEBC670)
  static let success = adaptive(light: 0x466B48, dark: 0x9BC79A)

  /// Fixed light paper and ink for exported artwork, even when the app is dark.
  static let exportPaper = fixed(0xFFFDFA)
  static let exportInk = fixed(0x1C1A17)
  static let exportMuted = fixed(0x69625A)
  static let exportBorder = fixed(0xE2DBD1)

  private static func fixed(_ hex: UInt32) -> Color {
    Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
  }

  private static func adaptive(light: UInt32, dark: UInt32,
    increasedLight: UInt32? = nil, increasedDark: UInt32? = nil) -> Color {
    Color(uiColor: UIColor { traits in
      let isDark = traits.userInterfaceStyle == .dark
      let increased = traits.accessibilityContrast == .high
      let hex = isDark ? (increased ? increasedDark ?? dark : dark)
        : (increased ? increasedLight ?? light : light)
      return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    })
  }
}
