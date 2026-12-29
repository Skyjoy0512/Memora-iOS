import SwiftUI

/// The answer as a shareable card: the real question and answer, with the
/// time they were written, so a screenshot becomes something worth keeping.
struct AIAnswerShareCard: View {
  var content: AIAnswerShareContent
  var width: CGFloat = 360

  private var height: CGFloat { (width * 1.22).rounded() }

  private var dateText: String {
    content.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened)
      .locale(Locale(identifier: "ja_JP")))
  }

  private var excerpt: AttributedString {
    let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    return (try? AttributedString(markdown: content.answer, options: options))
      ?? AttributedString(content.answer)
  }

  private var band: MemoraToneInk { content.tone.ink(isDark: false) }

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text(content.question.isEmpty ? "Memoraの回答" : content.question)
        .font(.footnote.weight(.medium))
        .foregroundStyle(band.sub)
        .lineLimit(2)

      Text(excerpt)
        .font(.system(size: 16))
        .lineSpacing(6)
        .foregroundStyle(band.text)
        .lineLimit(13)
        .frame(maxWidth: .infinity, alignment: .leading)

      Spacer(minLength: 0)

      HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
        Text(dateText)
          .font(.system(size: 10))
          .foregroundStyle(band.sub)
        Spacer(minLength: 0)
        MemoraWordmark(width: 87, color: band.text)
      }
    }
    .padding(24)
    .frame(width: width, height: height, alignment: .topLeading)
    .background(band.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
  }
}
