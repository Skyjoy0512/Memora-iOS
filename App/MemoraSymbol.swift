import SwiftUI

/// The Memora mark: one pen line whose three loops settle into a straight
/// stroke. `.full` is for launch, sign-in and large places; `.compact` is the
/// heavier drawing for 64 points and below. Screens never redraw it.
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

  private var sourceWidth: CGFloat {
    switch variant {
    case .full: MemoraBrandTokens.symbolWidth
    case .compact: MemoraBrandTokens.compactSymbolWidth
    }
  }

  private var height: CGFloat {
    switch variant {
    case .full: MemoraBrandTokens.height(forWidth: width)
    case .compact: MemoraBrandTokens.compactHeight(forWidth: width)
    }
  }

  var body: some View {
    let text = variant == .full ? MemoraMarkPath.full : MemoraMarkPath.compact
    Path(MemoraHandPath.cgPath(text, scale: width / sourceWidth))
      .fill(ink, style: FillStyle(eoFill: true))
      .frame(width: width, height: height)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Memora")
  }
}
