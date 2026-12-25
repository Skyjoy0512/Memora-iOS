import SwiftUI

struct SummaryStreamingView: View {
  var text: String

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        MemoraWritingMark(width: 24)
        Text("作成中")
          .font(MemoraTypography.caption)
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
