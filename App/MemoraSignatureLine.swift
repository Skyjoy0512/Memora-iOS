import CoreGraphics
import SwiftUI

/// The line that comes in from the left edge and turns into the mark. It signs
/// what leaves the app: share cards, summary posters and exported PDFs.
struct MemoraSignatureLine: Shape {
  /// 1 draws loops 28 points tall.
  var loopScale: CGFloat = 1

  func path(in rect: CGRect) -> Path {
    Path(Self.cgPath(width: rect.width, loopScale: loopScale))
      .offsetBy(dx: rect.minX, dy: rect.maxY - 3 * loopScale)
  }

  /// Baseline at y 0, y grows downwards, starts just outside x 0.
  static func cgPath(width: CGFloat, loopScale: CGFloat = 1) -> CGPath {
    let loops = MemoraHandPath.cgPath(MemoraInkGesture.signatureLoops, scale: loopScale / MemoraInkGesture.unit)
    let start = max(0, width - MemoraInkGesture.signatureLoopsWidth * loopScale)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: -4, y: -1))
    path.addCurve(to: CGPoint(x: start * 0.5, y: 0),
                  control1: CGPoint(x: start * 0.16, y: 1.2), control2: CGPoint(x: start * 0.34, y: 0.8))
    path.addCurve(to: CGPoint(x: start, y: 0),
                  control1: CGPoint(x: start * 0.66, y: -0.8), control2: CGPoint(x: start * 0.84, y: 1))
    path.addPath(loops, transform: CGAffineTransform(translationX: start, y: 0))
    return path
  }
}
