import SwiftUI

/// One picture to paste into a chat: the sentence, its drawing, and the lists.
struct NoteShareCard: View {
  var share: SummaryShare
  var tone: MemoraTone
  private static let width: CGFloat = 390

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
        Text(share.title)
          .summaryType(.strong, weight: .semibold)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(share.date)
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
      }
      if let headline = share.headline {
        Text(headline)
          .summaryType(.sentence)
          .lineSpacing(MemoraSpacing.xs)
      } else if let overview = share.overview {
        Text(MarkdownPlainText.make(overview))
          .font(MemoraTypography.readingBody)
          .lineSpacing(MemoraSpacing.xs)
      }
      if let view = share.coverView {
        SummaryViewDrawing(view: view, tone: tone, isCompact: true, isStill: true)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      section("変わったこと", share.views.map { .init(text: $0.title, view: $0) })
      section("決まったこと", share.decisions)
      section("宿題", share.tasks)
      section("まだ決まっていないこと", share.open)
      section("話したこと", share.topics)
      section("まだ聞いていないこと", share.askNext)
      section("自分のメモ", share.internalNotes)
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(MemoraSpacing.xxl)
    .frame(width: Self.width, alignment: .topLeading)
    .memoraTone(tone, radius: 0)
  }

  @ViewBuilder
  private func section(_ title: String, _ lines: [SummaryShare.Line]) -> some View {
    if !lines.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        Text(title)
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(.memoraQuiet)
          .padding(.bottom, MemoraSpacing.sm)
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          Rectangle().fill(.memoraChip).frame(height: 1)
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(MarkdownPlainText.inline(line.text))
              .font(MemoraTypography.body)
            ForEach(Array(((line.view.map(SummaryViewText.lines) ?? []) + line.details).enumerated()), id: \.offset) { _, detail in
              Text(MarkdownPlainText.inline(detail))
                .font(MemoraTypography.secondary)
                .foregroundStyle(.memoraQuiet)
            }
          }
          .padding(.vertical, MemoraSpacing.sm)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
  }
}
