import SwiftUI

/// Read-only written-so-far summary. It is never stored, shared or used for
/// tasks; only the validated final result replaces the record's summary.
enum SummaryStreamingPreview {
  static func visible(_ raw: String) -> String {
    guard let range = raw.range(of: "<memora-data>") else {
      return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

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
