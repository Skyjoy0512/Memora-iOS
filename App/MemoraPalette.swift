import SwiftUI
import UIKit

/// Content colors adapt independently of the system's floating glass layer.
/// The adopted Paper palette keeps the warm paper surfaces and status colours
/// from Brand Master v2.2; the secondary ink is six values darker so it still
/// clears 4.5:1 on the warm selection surface.
enum MemoraPalette {
  static let background = adaptive(light: 0xFCFBF8, dark: 0x191917)
  static let secondaryBackground = adaptive(light: 0xF8F5EF, dark: 0x1E1E1B)
  static let card = adaptive(light: 0xF5F2EB, dark: 0x232320)
  static let elevated = adaptive(light: 0xFFFFFF, dark: 0x2D2D28)
  static let textPrimary = adaptive(light: 0x292822, dark: 0xEDEAE2)
  static let textSecondary = adaptive(light: 0x6B685F, dark: 0xB3B0A6,
    increasedLight: 0x5F5C54, increasedDark: 0xD2CFC4)
  static let cardTextSecondary = textSecondary
  static let border = adaptive(light: 0xDCD8CF, dark: 0x45453F,
    increasedLight: 0x8A867D, increasedDark: 0x88857B)
  static let action = textPrimary
  static let actionLabel = adaptive(light: 0xFCFBF8, dark: 0x191917)
  static let selection = adaptive(light: 0xF0EADC, dark: 0x353530)
  static let focus = adaptive(light: 0x416DA5, dark: 0x8CB5EE)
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
