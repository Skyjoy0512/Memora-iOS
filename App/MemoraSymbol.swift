import SwiftUI

/// The monochrome Memora marks: the full six-bar mark and the compact
/// two-bar mark, both paired with one circle. The 552×120 and 264×120
/// geometries are the single source of truth; screens never redraw or recolor
/// individual pieces.
struct MemoraSymbol: View {
  enum Style {
    case automatic
    case black
    case white
  }

  enum Variant {
    case full
    case compact
  }

  var width: CGFloat = 48
  var style: Style = .automatic
  var variant: Variant = .full

  @Environment(\.colorScheme) private var colorScheme

  private var ink: Color {
    switch style {
    case .black: .black
    case .white: .white
    case .automatic: colorScheme == .dark ? .white : .black
    }
  }

  private var sourceSize: CGSize {
    switch variant {
    case .full:
      CGSize(width: MemoraBrandTokens.symbolWidth, height: MemoraBrandTokens.symbolHeight)
    case .compact:
      CGSize(width: MemoraBrandTokens.compactSymbolWidth,
        height: MemoraBrandTokens.compactSymbolHeight)
    }
  }

  private var height: CGFloat {
    switch variant {
    case .full: MemoraBrandTokens.height(forWidth: width)
    case .compact: MemoraBrandTokens.compactHeight(forWidth: width)
    }
  }

  var body: some View {
    Canvas { context, size in
      let source = sourceSize
      let scale = min(size.width / source.width, size.height / source.height)
      let origin = CGPoint(
        x: (size.width - source.width * scale) / 2,
        y: (size.height - source.height * scale) / 2)
      func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: origin.x + x * scale, y: origin.y + y * scale,
          width: w * scale, height: h * scale)
      }

      var path = Path()
      switch variant {
      case .full:
        path.addRect(rect(0, 0, 50, 120))
        path.addRect(rect(70, 0, 50, 120))
        path.addRect(rect(144, 0, 120, 50))
        path.addRect(rect(144, 70, 120, 50))
        path.addRect(rect(288, 0, 50, 120))
        path.addRect(rect(358, 0, 50, 120))
        path.addEllipse(in: rect(432, 0, 120, 120))
      case .compact:
        path.addRect(rect(0, 0, 50, 120))
        path.addRect(rect(70, 0, 50, 120))
        path.addEllipse(in: rect(144, 0, 120, 120))
      }
      context.fill(path, with: .color(ink))
    }
    .frame(width: width, height: height)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Memora")
  }
}
