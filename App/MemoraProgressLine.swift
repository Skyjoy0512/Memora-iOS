import SwiftUI

/// Known progress: a pen line drawn from the start to the end.
struct MemoraProgressLine: View {
  /// 0...1
  var value: Double
  var label: LocalizedStringKey = "進み具合"

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let lineWidth: CGFloat = 5

  var body: some View {
    let fraction = CGFloat(min(1, max(0, value.isFinite ? value : 0)))
    MemoraPenLine()
      .stroke(MemoraPalette.border, style: style)
      .overlay {
        MemoraPenLine()
          .trim(from: 0, to: fraction)
          .stroke(MemoraPalette.textPrimary, style: style)
          .opacity(fraction > 0 ? 1 : 0)
      }
      .frame(height: MemoraSpacing.md)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: fraction)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(label)
      .accessibilityValue(Text(Double(fraction), format: .percent.precision(.fractionLength(0))))
  }

  private var style: StrokeStyle {
    StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round)
  }
}

/// An almost straight stroke; the drift is fixed so it never jitters.
struct MemoraPenLine: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let steps = 48
    for index in 0...steps {
      let u = CGFloat(index) / CGFloat(steps)
      let drift = sin(u * 9) * 0.9 + sin(u * 21 + 1) * 0.35
      let point = CGPoint(x: rect.minX + 3 + (rect.width - 6) * u, y: rect.midY + drift)
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
  }
}
