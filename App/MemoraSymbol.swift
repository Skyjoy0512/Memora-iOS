import SwiftUI

/// The monochrome Memora mark: one circle and two horizontal bars of unequal
/// length. The 428:160 geometry is the single source of truth; screens never
/// redraw or recolor individual pieces.
struct MemoraSymbol: View {
  enum Style {
    case automatic
    case black
    case white
  }

  var width: CGFloat = 48
  var style: Style = .automatic

  @Environment(\.colorScheme) private var colorScheme

  private var ink: Color {
    switch style {
    case .black: .black
    case .white: .white
    case .automatic: colorScheme == .dark ? .white : .black
    }
  }

  var body: some View {
    Canvas { context, size in
      let scale = min(size.width / MemoraBrandTokens.symbolWidth,
        size.height / MemoraBrandTokens.symbolHeight)
      let origin = CGPoint(
        x: (size.width - MemoraBrandTokens.symbolWidth * scale) / 2,
        y: (size.height - MemoraBrandTokens.symbolHeight * scale) / 2)
      func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: origin.x + x * scale, y: origin.y + y * scale,
          width: w * scale, height: h * scale)
      }

      var path = Path()
      path.addEllipse(in: rect(0, 0, 160, 160))
      path.addRect(rect(183, 0, 210, 68))
      path.addRect(rect(183, 92, 245, 68))
      context.fill(path, with: .color(ink))
    }
    .frame(width: width, height: MemoraBrandTokens.height(forWidth: width))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Memora")
  }
}
