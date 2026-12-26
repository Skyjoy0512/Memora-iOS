import SwiftUI

/// The waiting drawing for a summary, with the visible streaming preview when
/// an engine already reports text. The preview stays below the waiting block so
/// the screen reads the same before and after the first tokens arrive.
struct SummaryStreamingView: View {
  var text: String

  var body: some View {
    VStack(spacing: MemoraSpacing.xxl) {
      VStack(spacing: MemoraSpacing.xxl) {
        MemoraFramePlayer(drawing: .summarizing, label: "一冊にまとめています")
          .frame(maxWidth: 320)
          .accessibilityHidden(true)
        VStack(spacing: MemoraSpacing.xs) {
          Text("一冊にまとめています")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("ほかの画面を見ていても続きます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .multilineTextAlignment(.center)
      }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("ai.waitingStatus")

      if !text.isEmpty {
        MarkdownDocumentView(markdown: SummaryStreamingPreview.visible(text))
          .accessibilityIdentifier("summary.streaming.text")
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("summary.streaming")
    .task(id: "summarizing") {
      AccessibilityNotification.Announcement("一冊にまとめています").post()
    }
  }
}
