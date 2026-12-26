import SwiftUI

extension View {
  /// The title of a screen appears letter by letter, from its first letter.
  /// The line breaks and the space it takes are final from the start. One per
  /// screen, on a `Text` in the content; bar titles stay as the system draws them.
  func memoraTitleReveal() -> some View {
    modifier(MemoraTitleReveal())
  }
}

private struct MemoraTitleReveal: ViewModifier {
  @Environment(\.memoraEntranceClock) private var clock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  func body(content: Content) -> some View {
    let isComplete = reduceMotion || (progress == 0 && clock?.isOpening == false)
    content
      .textRenderer(MemoraTitleRenderer(progress: isComplete ? 1 : progress))
      .onAppear {
        guard progress == 0 else { return }
        guard !reduceMotion, clock?.isOpening != false else { progress = 1; return }
        clock?.begin()
        withAnimation(reduceMotion ? nil : .linear(duration: MemoraTitleRenderer.duration).delay(0.05)) { progress = 1 }
      }
  }
}

/// Costs one draw per letter while it runs and one per line afterwards.
struct MemoraTitleRenderer: TextRenderer {
  static let duration = 0.74
  private static let letter = 0.32
  private static let longestTitle = 40

  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// Room for the letters that are still below their place.
  var displayPadding: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 14, trailing: 0) }

  func draw(layout: Text.Layout, in context: inout GraphicsContext) {
    guard progress < 1 else {
      for line in layout { context.draw(line) }
      return
    }
    var count = 0
    for line in layout { for run in line { count += run.count } }
    guard count <= Self.longestTitle else {
      var faded = context
      faded.opacity *= Self.eased(progress)
      for line in layout { faded.draw(line) }
      return
    }
    let step = min(0.03, (Self.duration - Self.letter) / Double(max(count, 1)))
    let time = progress * Self.duration
    var index = 0
    for line in layout {
      for run in line {
        for glyph in run {
          let shown = Self.eased((time - Double(index) * step) / Self.letter)
          index += 1
          guard shown > 0 else { continue }
          var letter = context
          letter.opacity *= shown
          letter.translateBy(x: 0, y: (1 - shown) * glyph.typographicBounds.rect.height * 0.26)
          letter.draw(glyph)
        }
      }
    }
  }

  private static func eased(_ value: Double) -> Double {
    1 - pow(1 - min(1, max(0, value)), 3)
  }
}
