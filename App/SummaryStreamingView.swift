import SwiftUI

struct SummaryStreamingView: View {
  var text: String

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Label("作成中", icon: .sparkles)
        .font(.footnote)
        .foregroundStyle(.secondary)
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
