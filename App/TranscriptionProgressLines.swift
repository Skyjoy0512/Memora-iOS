import SwiftUI

/// The part that is already readable. Names are added after the last part, so
/// none are shown here and none of these lines can be edited yet.
struct TranscriptionProgressLines: View {
  @ScaledMetric(relativeTo: .body) private var timeWidth: CGFloat = 52
  var progress: TranscriptionProgress

  var body: some View {
    if !progress.lines.isEmpty {
      LazyVStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("できたところ")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          Text("だれの声かは、最後に付きます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        ForEach(progress.lines) { line in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Text(MinutesDateFormat.clock(line.timestamp))
              .font(MemoraTypography.fact.monospacedDigit())
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minWidth: timeWidth, alignment: .leading)
            Text(line.text)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .accessibilityElement(children: .combine)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
