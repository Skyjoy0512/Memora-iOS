import SwiftUI

/// The answer while it is read aloud: the current phrase is full ink, phrases
/// already read and still to come are lighter, and tapping a phrase reads on
/// from there.
struct AnswerSpeechHighlightView: View {
  var phrases: [String]
  var currentIndex: Int
  var onSelect: (Int) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    AnswerSpeechFlowLayout(spacing: 0, lineSpacing: 4) {
      ForEach(Array(phrases.enumerated()), id: \.offset) { index, phrase in
        Button {
          InteractionFeedback.shared.send(.tap)
          onSelect(index)
        } label: {
          Text(phrase)
            .font(MemoraTypography.readingBody)
            .foregroundStyle(index == currentIndex
              ? MemoraPalette.textPrimary
              : MemoraPalette.textSecondary.opacity(0.45))
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, MemoraSpacing.xxs)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(index == currentIndex ? "\(phrase)、読み上げ中" : "\(phrase)、ここから読む")
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: currentIndex)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct AnswerSpeechFlowLayout: Layout {
  var spacing: CGFloat
  var lineSpacing: CGFloat

  private struct Line {
    var items: [(index: Int, size: CGSize)] = []
    var height: CGFloat = 0
    var width: CGFloat = 0
  }

  private struct Result {
    var lines: [Line]
    var width: CGFloat
    var height: CGFloat
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? .infinity
    let result = measure(subviews: subviews, maxWidth: width)
    return CGSize(width: proposal.width ?? result.width, height: result.height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let result = measure(subviews: subviews, maxWidth: bounds.width)
    var y = bounds.minY
    for line in result.lines {
      var x = bounds.minX
      for item in line.items {
        subviews[item.index].place(at: CGPoint(x: x, y: y),
                                   proposal: ProposedViewSize(item.size))
        x += item.size.width + spacing
      }
      y += line.height + lineSpacing
    }
  }

  private func measure(subviews: Subviews, maxWidth: CGFloat) -> Result {
    var lines: [Line] = []
    var current = Line()
    var x: CGFloat = 0
    var y: CGFloat = 0
    var widest: CGFloat = 0

    func flush() {
      guard !current.items.isEmpty else { return }
      widest = max(widest, current.width)
      lines.append(current)
      y += current.height + lineSpacing
      current = Line()
      x = 0
    }

    for index in subviews.indices {
      var size = subviews[index].sizeThatFits(.unspecified)
      if maxWidth.isFinite, size.width > maxWidth {
        size = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
      }
      if x > 0, maxWidth.isFinite, x + size.width > maxWidth { flush() }
      current.items.append((index, size))
      current.width = max(current.width, x + size.width)
      current.height = max(current.height, size.height)
      x += size.width + spacing
      if maxWidth.isFinite, x >= maxWidth { flush() }
    }
    flush()
    let height = max(0, y - lineSpacing)
    return Result(lines: lines, width: widest.isFinite ? widest : 0, height: height)
  }
}
