import SwiftUI

/// The answer while it is read aloud: the current phrase is full ink, phrases
/// already read and still to come are lighter. Each paragraph stays one piece of
/// text, so its lines break as usual; tapping a paragraph reads on from it.
struct AnswerSpeechHighlightView: View {
  var phrases: [String]
  var currentIndex: Int
  var onSelect: (Int) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let paragraphs = AnswerSpeechPhrases.paragraphs(phrases)
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      ForEach(paragraphs, id: \.lowerBound) { range in
        Button {
          InteractionFeedback.shared.send(.tap)
          onSelect(range.lowerBound)
        } label: {
          Text(text(range))
            .font(MemoraTypography.readingBody)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(range.contains(currentIndex) ? "読み上げています" : "ここから読みます")
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: currentIndex)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func text(_ range: Range<Int>) -> AttributedString {
    var result = AttributedString()
    for index in range {
      let phrase = phrases[index].trimmingCharacters(in: .newlines)
      var piece = AttributedString(phrase)
      piece.foregroundColor = index == currentIndex
        ? MemoraPalette.textPrimary : MemoraPalette.textSecondary.opacity(0.6)
      result += piece
    }
    return result
  }
}
