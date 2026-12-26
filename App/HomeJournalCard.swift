import SwiftUI

/// The evening card on Home. After the reminder time, when the day has a
/// recap worth reading, it takes the calendar card's place and opens the
/// journal's recap. It only reads the recap and the day line that already
/// exist; nothing is created here.
struct HomeJournalCard: View {
  var recap: JournalDailyRecap
  var segments: [MemoraDayLine.Segment]
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        HStack(spacing: MemoraSpacing.sm) {
          Text("今日のふりかえり")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
          Spacer(minLength: 0)
          MemoraDisclosureArrow()
        }
        Text(recap.heading)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        MemoraDayLine(
          segments: segments.isEmpty ? [.init(kind: .quiet, length: 300)] : segments,
          axis: .horizontal,
          lineWidth: 2.2,
          isWritten: false
        )
        .frame(maxWidth: 300, alignment: .leading)
        .frame(height: 34)
      }
      .padding(.horizontal, MemoraSpacing.lg + MemoraSpacing.xs)
      .padding(.vertical, MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 121, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel("今日のふりかえり、\(recap.heading)")
    .accessibilityHint("ふりかえりを開きます")
  }
}
