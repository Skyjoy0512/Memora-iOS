import SwiftUI
import UIKit

/// The widget target does not compile the app catalog, so it keeps a small
/// four-colour copy of the adopted mark and the Paper surfaces it needs.
enum MemoraWidgetBrand {
  static let background = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0x19 / 255, green: 0x19 / 255, blue: 0x17 / 255, alpha: 1)
      : UIColor(red: 0xFC / 255, green: 0xFB / 255, blue: 0xF8 / 255, alpha: 1)
  })

  static let ink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0xED / 255, green: 0xEA / 255, blue: 0xE2 / 255, alpha: 1)
      : UIColor(red: 0x29 / 255, green: 0x28 / 255, blue: 0x22 / 255, alpha: 1)
  })
}

struct MemoraWidgetMark: View {
  var width: CGFloat = 24

  var body: some View {
    Image("MemoraWidgetSymbol")
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 96 / 100)
      .accessibilityLabel("Memora")
  }
}
