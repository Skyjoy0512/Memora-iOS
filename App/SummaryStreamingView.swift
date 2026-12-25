import SwiftUI

struct SummaryStreamingView: View {
  var text: String

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        MemoraWritingMark(width: MemoraBrandTokens.inlineSymbolWidth)
        Text("作成中")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .accessibilityElement(children: .combine)
      if !text.isEmpty {
        MarkdownDocumentView(markdown: text)
          .accessibilityIdentifier("summary.streaming.text")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("summary.streaming")
  }
}
