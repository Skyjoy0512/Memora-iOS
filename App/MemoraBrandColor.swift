import SwiftUI

/// The approved brand ink and surfaces. The symbol follows the appearance the
/// app already applies to its windows; the wordmark is tinted at draw time.
enum MemoraBrandColor {
  static let black = Color(red: 0x11 / 255, green: 0x11 / 255, blue: 0x11 / 255)
  static let white = Color.white
  static let warmNeutral = Color(red: 0xF5 / 255, green: 0xF2 / 255, blue: 0xEB / 255)

  static let primary = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 1, green: 1, blue: 1, alpha: 1)
      : UIColor(red: 0x11 / 255, green: 0x11 / 255, blue: 0x11 / 255, alpha: 1)
  })
}
