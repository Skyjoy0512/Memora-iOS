#if DEBUG
import SwiftUI
import UIKit

/// The upstream defaults, with Memora's monochrome palette.
enum ReferenceTabsStyle {
  static func style(for scheme: ColorScheme, increasedContrast: Bool) -> TabsBar.Style {
    var style = TabsBar.Style()
    style.spacing = 82
    style.pillSize = CGSize(width: 66, height: 40)
    style.labels = false
    style.pillColor = scheme == .dark
      ? UIColor(red: 0x41 / 255, green: 0x41 / 255, blue: 0x41 / 255, alpha: 1)
      : UIColor(red: 0xED / 255, green: 0xED / 255, blue: 0xED / 255, alpha: 1)
    style.tint = scheme == .dark
      ? UIColor(red: (increasedContrast ? 0xD4 : 0xAF) / 255,
                green: (increasedContrast ? 0xD4 : 0xAF) / 255,
                blue: (increasedContrast ? 0xD4 : 0xAF) / 255, alpha: 1)
      : UIColor(red: (increasedContrast ? 0x52 : 0x5D) / 255,
                green: (increasedContrast ? 0x52 : 0x5D) / 255,
                blue: (increasedContrast ? 0x52 : 0x5D) / 255, alpha: 1)
    style.selectedTint = scheme == .dark
      ? .white
      : UIColor(red: 0x0D / 255, green: 0x0D / 255, blue: 0x0D / 255, alpha: 1)
    style.holdDelay = .seconds(0.15)
    style.menuDelay = .seconds(0.5)
    style.stretchReduction = 0
    style.raisedScale = 1.15
    style.raisedOffset = 34
    style.menuDim = 0.2
    style.restDrift = 10
    style.menuLeave = 12
    return style
  }
}
#endif
