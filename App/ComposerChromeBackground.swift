import SwiftUI

/// Draws the composer's glass surface. While the footer collapses, only this
/// background grows into the former capture-button slot; the text field keeps
/// its width and identity, and all four corners keep the same radius.
struct ComposerChromeBackground: View {
  var cornerRadius: CGFloat
  var extensionWidth: CGFloat
  var collapseState: RootTabScrollState?

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let progress = collapseState?.displayProgress(reduceMotion: reduceMotion) ?? 0
    let opaque = typeSize.isAccessibilitySize || reduceTransparency
    let shape = ComposerBackgroundShape(cornerRadius: cornerRadius)
    GeometryReader { proxy in
      let expandedWidth = proxy.size.width + extensionWidth * progress
      Group {
        if opaque {
          shape.fill(MemoraPalette.background)
        } else {
          shape.fill(.clear)
            .memoraGlass(in: shape, interactive: true, backed: false)
        }
      }
      .frame(width: expandedWidth, height: proxy.size.height, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

private struct ComposerBackgroundShape: Shape {
  var cornerRadius: CGFloat

  var animatableData: CGFloat {
    get { cornerRadius }
    set { cornerRadius = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let limit = min(rect.width, rect.height) / 2
    let leading = min(cornerRadius, limit)
    let trailing = leading
    return UnevenRoundedRectangle(
      topLeadingRadius: leading,
      bottomLeadingRadius: leading,
      bottomTrailingRadius: trailing,
      topTrailingRadius: trailing,
      style: .continuous
    )
    .path(in: rect)
  }
}
