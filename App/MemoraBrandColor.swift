import SwiftUI

/// Brand ink is strictly monochrome. Functional status colours stay in
/// `MemoraPalette`; they are not part of the brand mark.
enum MemoraBrandColor {
  static let black = Color.black
  static let white = Color.white

  static let primary = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? .white : .black
  })
}
