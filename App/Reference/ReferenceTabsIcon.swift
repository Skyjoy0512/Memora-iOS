#if DEBUG
import SwiftUI
import UIKit

/// Lucide glyphs for the upstream segmented control. Template images let the
/// control apply its own tint to the normal and selected rows. The rendered
/// images are cached so a SwiftUI update does not rebuild the control's items.
@MainActor
enum ReferenceTabsIcon {
  private static let size: CGFloat = 21
  private static var cache: [String: UIImage] = [:]

  static func image(for tab: RootTab, filled: Bool) -> UIImage {
    let key = "\(tab.rawValue)-\(filled ? "filled" : "outline")"
    if let cached = cache[key] { return cached }
    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    let glyphKey = filled ? tab.filledHandGlyphKey : tab.handGlyphKey
    let path = MemoraHandPath.cgPath(MemoraHandGlyphs.table[glyphKey] ?? "",
      scale: size / MemoraHandPath.grid)
    let rendered = UIGraphicsImageRenderer(size: bounds.size).image { context in
      let cg = context.cgContext
      cg.setFillColor(UIColor.black.cgColor)
      cg.addPath(path)
      cg.fillPath(using: .evenOdd)
    }
    let image = rendered.withRenderingMode(.alwaysTemplate)
    cache[key] = image
    NavigationDiagnostics.shared.iconRenderCount += 1
    return image
  }
}
#endif
