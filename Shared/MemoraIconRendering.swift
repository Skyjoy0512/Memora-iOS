import CoreGraphics
import Foundation
import SwiftUI

/// One template renderer for SwiftUI, UIKit and widgets. Every interface glyph
/// is a filled hand-drawn outline on a 24-point grid, so the pen keeps the same
/// proportion at every size.
enum MemoraIconRendering {
  static let scale: CGFloat = 3

  static func image(_ icon: MemoraIcon, size: CGFloat) -> CGImage? {
    guard size.isFinite, size > 0, size <= 256,
          let text = MemoraHandGlyphs.table[icon.glyphKey] else { return nil }
    let pixels = max(1, Int((size * scale).rounded(.up)))
    guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
      bytesPerRow: pixels * 4, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)
    context.setShouldAntialias(true)
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.addPath(MemoraHandPath.cgPath(text, scale: size / MemoraHandPath.grid))
    context.fillPath(using: .evenOdd)
    return context.makeImage()
  }
}
