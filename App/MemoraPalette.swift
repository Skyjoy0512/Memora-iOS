import SwiftUI
import UIKit

/// Neutral semantic palette. Brand colour is monochrome; red, warning and
/// success remain functional state colours and are intentionally not gray.
enum MemoraPalette {
  static let background = adaptive(light: 0xF8F8F8, dark: 0x212121)
  static let secondaryBackground = adaptive(light: 0xEEEEEE, dark: 0x2C2C2C)
  static let card = adaptive(light: 0xFFFFFF, dark: 0x2C2C2C)
  static let elevated = adaptive(light: 0xFFFFFF, dark: 0x333333)
  static let textPrimary = adaptive(light: 0x141414, dark: 0xFFFFFF)
  static let textSecondary = adaptive(light: 0x666666, dark: 0xB3B3B3,
    increasedLight: 0x404040, increasedDark: 0xDDDDDD)
  static let cardTextSecondary = textSecondary
  static let border = adaptive(light: 0xDDDDDD, dark: 0x404040,
    increasedLight: 0x808080, increasedDark: 0x808080)
  /// Transient full-screen scrim used while an export is in progress.
  static let scrim = Color.black.opacity(0.08)
  static let action = textPrimary
  static let actionLabel = adaptive(light: 0xFFFFFF, dark: 0x000000)
  static let selection = adaptive(light: 0xE7E7E7, dark: 0x404040)
  static let focus = adaptive(light: 0x404040, dark: 0xC7C7C7)
  /// The compact calendar row: a white card with a warm hairline and a quieter
  /// date tile. Kept as tokens so dark mode is derived, not hardcoded.
  static let calendarCardBorder = adaptive(light: 0xE3E1E1, dark: 0x454545)
  static let calendarTile = adaptive(light: 0xF3F3F3, dark: 0x383838)
  static let calendarMonth = adaptive(light: 0xE94235, dark: 0xF07A6E)

  static let danger = adaptive(light: 0xA04335, dark: 0xF0A18E)
  static let warning = adaptive(light: 0x805900, dark: 0xEBC670)
  static let success = adaptive(light: 0x466B48, dark: 0x9BC79A)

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
