import SwiftUI
import UIKit

/// The widget target does not compile the app catalog, so it keeps a small
/// copy of the mark and of the paper and ink colours it needs.
enum MemoraWidgetBrand {
  static let background = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0x2D / 255, green: 0x2B / 255, blue: 0x29 / 255, alpha: 1)
      : UIColor(red: 0xF9 / 255, green: 0xF5 / 255, blue: 0xF0 / 255, alpha: 1)
  })

  static let ink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0xF7 / 255, green: 0xF4 / 255, blue: 0xF0 / 255, alpha: 1)
      : UIColor(red: 0x1C / 255, green: 0x1A / 255, blue: 0x17 / 255, alpha: 1)
  })
}

struct MemoraWidgetMark: View {
  var width: CGFloat = 24

  var body: some View {
    Image("MemoraWidgetSymbol")
      .renderingMode(.template)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 120 / 264)
      .foregroundStyle(MemoraWidgetBrand.ink)
      .accessibilityLabel("Memora")
  }
}
