import SwiftUI
import UIKit

/// The widget target does not compile the app catalog, so it keeps a small
/// monochrome copy of the mark and the neutral surfaces it needs.
enum MemoraWidgetBrand {
  static let background = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0x21 / 255, green: 0x21 / 255, blue: 0x21 / 255, alpha: 1)
      : UIColor(red: 0xF8 / 255, green: 0xF8 / 255, blue: 0xF8 / 255, alpha: 1)
  })

  static let ink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? .white : .black
  })
}

struct MemoraWidgetMark: View {
  var width: CGFloat = 24

  var body: some View {
    Image("MemoraWidgetSymbol")
      .renderingMode(.template)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 160 / 428)
      .foregroundStyle(MemoraWidgetBrand.ink)
      .accessibilityLabel("Memora")
  }
}
