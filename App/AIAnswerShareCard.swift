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

  private let paper = MemoraPalette.exportPaper
  private let ink = MemoraPalette.exportInk
  private let border = MemoraPalette.exportBorder

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text(content.question.isEmpty ? "Memoraの回答" : content.question)
        .font(.footnote.weight(.medium))
        .foregroundStyle(ink.opacity(0.55))
        .lineLimit(2)

      Text(excerpt)
        .font(.system(size: 15))
        .lineSpacing(5)
        .foregroundStyle(ink.opacity(0.86))
        .lineLimit(12)
        .frame(maxWidth: .infinity, alignment: .leading)

      Spacer(minLength: 0)

      HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
        MemoraSignatureLine(loopScale: 0.95)
          .stroke(ink, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
          .frame(width: 190, height: 30)
        Spacer(minLength: 0)
        MemoraWordmark(width: 87, color: ink)
      }
      Text(dateText)
        .font(.system(size: 10))
        .foregroundStyle(ink.opacity(0.55))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .padding(22)
    .frame(width: width, height: height, alignment: .topLeading)
    .background(paper, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 24, style: .continuous)
        .strokeBorder(border, lineWidth: 1)
    }
  }
}
