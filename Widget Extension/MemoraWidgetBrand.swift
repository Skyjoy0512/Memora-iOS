import SwiftUI
import UIKit

/// The widget target does not compile the app catalog, so it keeps a small
/// copy of the mark and of the paper and ink colours it needs.
enum MemoraWidgetBrand {
  static let background = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0x2B / 255, green: 0x2B / 255, blue: 0x2B / 255, alpha: 1)
      : UIColor(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF2 / 255, alpha: 1)
  })

  static let ink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255, alpha: 1)
      : UIColor(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1A / 255, alpha: 1)
  })

  /// Height per point of width for the current 246.95 × 110.48 mark.
  static let symbolAspectRatio: CGFloat = 110.48 / 246.95
}

struct MemoraWidgetMark: View {
  var width: CGFloat = 24
  var tint: Color? = nil

  var body: some View {
    Image("MemoraWidgetSymbol")
      .renderingMode(.template)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * MemoraWidgetBrand.symbolAspectRatio)
      .foregroundStyle(tint ?? MemoraWidgetBrand.ink)
      .accessibilityLabel("Memora")
  }
}
