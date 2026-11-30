#if DEBUG
import LucideSwift
import SwiftUI
import UIKit

/// Lucide glyphs for the upstream segmented control. Template images let the
/// control apply its own tint to the normal and selected rows.
enum ReferenceTabsIcon {
  private static let size: CGFloat = 21

  static func image(for tab: RootTab, filled: Bool) -> UIImage {
    let shape = tab.symbol.lucideName.shape
    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    let image = UIGraphicsImageRenderer(size: bounds.size).image { context in
      let cg = context.cgContext
      cg.setFillColor(UIColor.black.cgColor)
      cg.setStrokeColor(UIColor.black.cgColor)
      cg.setLineWidth(2)
      cg.setLineCap(.round)
      cg.setLineJoin(.round)
      if filled {
        cg.addPath(shape.closedPath(in: bounds).cgPath)
        cg.fillPath(using: .evenOdd)
        cg.addPath(shape.openPath(in: bounds).cgPath)
        cg.strokePath()
      } else {
        cg.addPath(shape.path(in: bounds).cgPath)
        cg.strokePath()
      }
    }
    return image.withRenderingMode(.alwaysTemplate)
  }
}
#endif
