import SwiftUI

/// A small ruler for playback speed. Turning the finger across the dial turns
/// the ticks continuously; releasing settles on the nearest allowed rate.
struct MeetingPlaybackSpeedDial: View {
  var rate: Float
  var onCommit: (Float) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dragRate: Float?
  @State private var dragStart: Float?
  @State private var shownRate: Float?
  @State private var lastHaptic: Float?

  private var rates: [Float] { MinutesLayout.playbackRates }
  private var minimumRate: Float { rates.first ?? 0.5 }
  private var maximumRate: Float { rates.last ?? 2 }

  var body: some View {
    let shown = dragRate ?? shownRate ?? rate
    Button {
      commit(nearest(to: nextRate(from: rate)))
    } label: {
      VStack(spacing: MemoraSpacing.xxs) {
        Text(label(shown))
          .font(MemoraTypography.metadata.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(MemoraPalette.textPrimary)
          .contentTransition(reduceMotion ? .identity : .numericText())
        Canvas { context, size in
          drawTicks(context: &context, size: size, shown: shown)
        }
        .frame(width: 84, height: 22)
      }
      .frame(minWidth: 84, minHeight: 56)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .highPriorityGesture(
      DragGesture(minimumDistance: 6)
        .onChanged { value in
          let start = dragStart ?? rate
          if dragStart == nil { dragStart = start; lastHaptic = nil }
          let raw = min(max(start + Float(value.translation.width) * 0.012, minimumRate), maximumRate)
          dragRate = raw
          let quarter = nearest(to: raw)
          if lastHaptic != quarter {
            lastHaptic = quarter
            InteractionFeedback.shared.send(.selection)
          }
        }
        .onEnded { _ in
          let raw = dragRate ?? rate
          dragStart = nil
          dragRate = nil
          lastHaptic = nil
          commit(nearest(to: raw))
        }
    )
    .onChange(of: rate) { _, newValue in
      guard dragRate == nil else { return }
      if reduceMotion { shownRate = newValue }
      else { withAnimation(.interpolatingSpring(stiffness: 260, damping: 20)) { shownRate = newValue } }
    }
    .accessibilityLabel("再生速度")
    .accessibilityValue(label(shown))
    .accessibilityHint("横に動かすと速さを選べます")
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: commit(nextRate(from: rate))
      case .decrement: commit(previousRate(from: rate))
      @unknown default: break
      }
    }
  }

  private func drawTicks(context: inout GraphicsContext, size: CGSize, shown: Float) {
    let centerX = size.width / 2
    let step = 0.25 as Float
    let spacing: CGFloat = 9
    let lower = Int(floor(Double((shown - 0.75) / step)))
    let upper = Int(ceil(Double((shown + 0.75) / step)))
    for index in lower...upper {
      let value = Float(index) * step
      guard value >= minimumRate - 0.001, value <= maximumRate + 0.001 else { continue }
      let x = centerX + CGFloat((value - shown) / step) * spacing
      guard x >= 2, x <= size.width - 2 else { continue }
      let distance = abs(x - centerX) / (size.width / 2)
      let isMajor = rates.contains { abs($0 - value) < 0.001 }
      let height: CGFloat = isMajor ? 14 : 8
      var path = Path()
      path.move(to: CGPoint(x: x, y: size.height / 2 - height / 2))
      path.addLine(to: CGPoint(x: x, y: size.height / 2 + height / 2))
      context.stroke(path, with: .color(MemoraPalette.textPrimary.opacity(1 - Double(distance) * 0.78)),
                     style: StrokeStyle(lineWidth: isMajor ? 2 : 1.4, lineCap: .round))
    }
    let dot = Path(ellipseIn: CGRect(x: centerX - 2.4, y: size.height - 1, width: 4.8, height: 4.8))
    context.fill(dot, with: .color(MemoraPalette.textPrimary))
  }

  private func nearest(to value: Float) -> Float {
    rates.min { abs($0 - value) < abs($1 - value) } ?? value
  }

  private func nextRate(from value: Float) -> Float {
    guard let index = rates.firstIndex(where: { abs($0 - value) < 0.001 }) else { return rates.first ?? 1 }
    return rates[(index + 1) % rates.count]
  }

  private func previousRate(from value: Float) -> Float {
    guard let index = rates.firstIndex(where: { abs($0 - value) < 0.001 }) else { return rates.first ?? 1 }
    return rates[(index - 1 + rates.count) % rates.count]
  }

  private func commit(_ value: Float) {
    InteractionFeedback.shared.send(.selection)
    if reduceMotion { shownRate = value }
    else {
      withAnimation(.interpolatingSpring(stiffness: 260, damping: 20)) { shownRate = value }
    }
    onCommit(value)
  }

  private func label(_ value: Float) -> String {
    let number = value == value.rounded() ? String(Int(value)) : String(format: "%g", value)
    return "\(number)倍"
  }
}
