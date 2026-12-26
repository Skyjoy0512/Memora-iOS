import SwiftUI

/// まとめ方の小さい紙。紙が出てから、中身を上から1行ずつ書く。
/// 止まった時の見た目は `MemoraTemplateThumb` と同じ。
struct MemoraDrawnTemplateThumb: View {
  /// Nil is おまかせ.
  var choice: SummaryTemplateChoice?
  var width: CGFloat = 60
  /// Seconds before this sheet starts, so sheets side by side follow each other.
  var delay: Double = 0

  @Environment(\.memoraEntranceClock) private var clock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var time: Double = 0
  @State private var hasEntered = false

  var body: some View {
    let name = MemoraTemplateThumb.name(of: choice)
    let isDone = reduceMotion || (!hasEntered && clock?.isOpening == false)
    ZStack {
      layer("\(name)-paper")
      layer("\(name)-lines")
        .modifier(MemoraLinesWritten(time: isDone ? MemoraLinesWritten.duration : time))
    }
    .frame(width: width)
    .accessibilityHidden(true)
    .onAppear {
      guard !hasEntered else { return }
      hasEntered = true
      guard !reduceMotion, clock?.isOpening != false else { time = MemoraLinesWritten.duration; return }
      withAnimation(reduceMotion ? nil : .linear(duration: MemoraLinesWritten.duration).delay(0.2 + delay)) {
        time = MemoraLinesWritten.duration
      }
    }
  }

  private func layer(_ name: String) -> some View {
    Image("TemplateThumbs/Layers/\(name)")
      .resizable()
      .aspectRatio(3 / 4, contentMode: .fit)
  }
}

/// Eight bands, each opened from its left edge just after the one above it.
private struct MemoraLinesWritten: ViewModifier, Animatable {
  static let duration = 0.95
  private static let bands = 8

  var time: Double

  nonisolated var animatableData: Double {
    get { time }
    set { time = newValue }
  }

  func body(content: Content) -> some View {
    content.mask {
      VStack(spacing: 0) {
        ForEach(0..<Self.bands, id: \.self) { band in
          Rectangle()
            .scaleEffect(x: min(1, max(0, (time - Double(band) * 0.09) / 0.32)), anchor: .leading)
        }
      }
    }
  }
}
