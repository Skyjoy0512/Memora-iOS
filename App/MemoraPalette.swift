import SwiftUI
import UIKit

/// Paper and ink. Light is a pale neutral gray with white surfaces; dark is a
/// soft neutral gray, never black. No surface or text carries a tint.
/// Red, warning and success remain functional state colours.
enum MemoraPalette {
  static let background = adaptive(light: 0xF2F2F2, dark: 0x2B2B2B)
  static let secondaryBackground = adaptive(light: 0xEAEAEA, dark: 0x242424)
  static let card = adaptive(light: 0xFFFFFF, dark: 0x353535)
  /// Same card tone as a dynamic UIKit colour, so a form row's system surface
  /// can use it without replacing the row background container.
  static let cardUIColor = UIColor { traits in
    UIColor(white: traits.userInterfaceStyle == .dark ? 53.0 / 255 : 1, alpha: 1)
  }
  static let elevated = adaptive(light: 0xFFFFFF, dark: 0x3E3E3E)
  static let textPrimary = adaptive(light: 0x1A1A1A, dark: 0xF5F5F5)
  static let textSecondary = adaptive(light: 0x616161, dark: 0xB9B9B9,
    increasedLight: 0x414141, increasedDark: 0xDEDEDE)
  static let cardTextSecondary = textSecondary
  /// List supporting text (time, length, folder, preview) and the quiet
  /// status chip. Exact reference values; high contrast darkens the text.
  static let listSecondary = adaptive(light: 0x6E6E6E, dark: 0xA3A3A3,
    increasedLight: 0x4A4A4A, increasedDark: 0xC8C8C8)
  static let selectedListSecondary = adaptive(light: 0x5A5A5A, dark: 0xC4C4C4,
    increasedLight: 0x3F3F3F, increasedDark: 0xDADADA)
  static let statusChipBackground = adaptive(light: 0xEAEAEA, dark: 0x3A3A3A)
  /// Question pills under a note, in Ask AI and in folder chat.
  static let questionCardBackground = adaptive(light: 0xE6E6E6, dark: 0x3A3A3A)
  static let statusChipText = adaptive(light: 0x666666, dark: 0xA3A3A3,
    increasedLight: 0x454545, increasedDark: 0xC8C8C8)
  static let border = adaptive(light: 0xE1E1E1, dark: 0x464646,
    increasedLight: 0x7D7D7D, increasedDark: 0x8A8A8A)
  /// Transient full-screen scrim used while an export is in progress.
  static let scrim = Color.black.opacity(0.08)
  /// Keeps a white number readable on a photo.
  static let photoShade = fixed(0x000000).opacity(0.38)
  static let photoLabel = fixed(0xFFFFFF)
  static let action = textPrimary
  static let actionLabel = adaptive(light: 0xFFFFFF, dark: 0x1A1A1A)
  /// Swipe buttons draw a white label, so this stays dark in both modes.
  static let swipeAction = fixed(0x6B6B6B)
  /// A switch keeps its white knob, so its track cannot be white in dark mode.
  static let switchOn = adaptive(light: 0x1A1A1A, dark: 0x8C8C8C)
  static let selection = adaptive(light: 0xE3E3E3, dark: 0x464646)
  /// Marks a search term. The sand of `MemoraTone.suna`, light and dark.
  static let highlight = adaptive(
    light: MemoraTone.suna.values(isDark: false).surface,
    dark: MemoraTone.suna.values(isDark: true).surface)
  static let focus = adaptive(light: 0x414141, dark: 0xCBCBCB)
  /// The compact calendar row: a white card with a gray hairline and a quieter
  /// date tile. Kept as tokens so dark mode is derived, not hardcoded.
  static let calendarCardBorder = adaptive(light: 0xE0E0E0, dark: 0x505050)
  static let calendarTile = adaptive(light: 0xEFEFEF, dark: 0x404040)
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
