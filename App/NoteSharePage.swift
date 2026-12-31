import SwiftUI

/// One A4 page: the sentence of the note on its folder's colour, what was
/// decided and who does what on the left, what was said on the right.
struct NoteSharePage: View {
  static let paper = CGSize(width: 595, height: 842)
  var share: SummaryShare
  var tone: MemoraTone

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      cover
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        if let overview = share.overview {
          Text(MarkdownPlainText.make(overview))
            .font(MemoraTypography.secondary)
            .lineSpacing(MemoraSpacing.xs)
            .fixedSize(horizontal: false, vertical: true)
        }
        HStack(alignment: .top, spacing: MemoraSpacing.xxl) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
            section("変わったこと", pictures(share.views))
            section("決まったこと", share.decisions)
            section("宿題", share.tasks)
            section("まだ決まっていないこと", share.open)
            section("まだ聞いていないこと", share.askNext)
          }
          .frame(maxWidth: .infinity, alignment: .topLeading)
          if hasTalk {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
              section("話したこと", share.topics)
              if !share.figures.isEmpty { figures }
              section("自分のメモ", share.internalNotes)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
          }
        }
      }
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.group)
      .padding(.vertical, MemoraSpacing.xxl)
    }
    .frame(width: Self.paper.width, alignment: .topLeading)
    .background(MemoraPalette.card)
  }

  private var hasTalk: Bool { !share.topics.isEmpty || !share.figures.isEmpty || !share.internalNotes.isEmpty }

  private var cover: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.xxl) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text([share.date, share.place].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
        Text(share.title)
          .summaryType(share.headline == nil ? .sentence : .strong, weight: share.headline == nil ? .regular : .semibold)
        if let headline = share.headline {
          Text(headline)
            .summaryType(.sentence)
            .lineSpacing(MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.sm)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      if let view = share.coverView {
        SummaryViewDrawing(view: view, tone: tone, isCompact: true, isStill: true)
          .frame(maxWidth: 220, alignment: .trailing)
      }
    }
    .padding(.horizontal, MemoraSpacing.group)
    .padding(.vertical, MemoraSpacing.section)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraTone(tone, radius: 0)
  }

  private func pictures(_ views: [SummaryView]) -> [SummaryShare.Line] {
    views.map { .init(text: $0.title, details: SummaryViewText.lines($0)) }
  }

  @ViewBuilder
  private func section(_ title: String, _ lines: [SummaryShare.Line]) -> some View {
    if !lines.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        heading(title)
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(MarkdownPlainText.inline(line.text))
              .font(MemoraTypography.secondary.weight(line.details.isEmpty && line.view == nil ? .regular : .semibold))
            ForEach(Array(((line.view.map(SummaryViewText.lines) ?? []) + line.details).enumerated()), id: \.offset) { _, detail in
              HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
                Text("↳")
                Text(MarkdownPlainText.inline(detail))
              }
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
          .padding(.vertical, MemoraSpacing.sm)
          .frame(maxWidth: .infinity, alignment: .leading)
          rule
        }
      }
    }
  }

  private var figures: some View {
    VStack(alignment: .leading, spacing: 0) {
      heading("出てきた数と日")
      ForEach(Array(share.figures.enumerated()), id: \.offset) { _, figure in
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
          Text(figure.label)
          Spacer(minLength: 0)
          Text(figure.value).fontWeight(.semibold)
        }
        .font(MemoraTypography.secondary)
        .padding(.vertical, MemoraSpacing.sm)
        rule
      }
    }
  }

  private func heading(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.rowTitle)
      .padding(.bottom, MemoraSpacing.xs)
  }

  private var rule: some View {
    Rectangle().fill(MemoraPalette.border).frame(height: 1)
  }
}

extension SummaryShare {
  /// The picture beside the sentence, when it reads at that size.
  var coverView: SummaryView? { cover.flatMap { SummaryViewPlacement.fitsCover($0) ? $0 : nil } }
}
