#if DEBUG
import SwiftUI

/// Deterministic gallery fixture for the read-only summary streaming preview.
/// It feeds cumulative snapshots, including an incomplete data marker, through
/// the same SummaryStreamingPreview.visible transform as production.
struct SummaryStreamingExampleView: View {
  private static let chunks = [
    "## 会議の概要\n予算は12万円。",
    "## 会議の概要\n予算は12万円。\n来週共有する。",
    "## 会議の概要\n予算は12万円。\n来週共有する。\n<memora",
    "## 会議の概要\n予算は12万円。\n来週共有する。\n<memora-data>{\"templateID\":\"builtin.meetingMinutes\"}</memora-data>"
  ]
  @State private var step = 0

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        SummaryStreamingView(text: SummaryStreamingPreview.visible(
          step == 0 ? "" : Self.chunks[min(step, Self.chunks.count) - 1]))
        Button("次の受信を確認", icon: .chevronRight) {
          if step < Self.chunks.count { step += 1 }
        }
        .accessibilityIdentifier("summary.streaming.next")
        Text("累積スナップショットを同じプレビューへ渡します。モデル・外部APIは使いません。")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      .padding(MemoraSpacing.screen)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(MemoraPalette.background)
    .navigationTitle("要約のストリーミング")
    .navigationBarTitleDisplayMode(.inline)
  }
}
#endif
