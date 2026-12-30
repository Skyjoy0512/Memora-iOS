import SwiftUI

/// The day in three plain figures, between two thin lines.
struct JournalDayNumbers: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var statistics: ReviewStatistics

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.md))
      : AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
    VStack(spacing: MemoraSpacing.lg) {
      MemoraRowDivider()
      layout {
        // A figure of zero says nothing about the day, so it stays away.
        if statistics.meetingCount > 0 {
          figure("会議", "\(statistics.meetingCount)件")
        }
        if statistics.meetingSeconds >= 60 {
          figure("話した時間", MemoraFormat.durationLabel(statistics.meetingSeconds))
        }
        if statistics.completedTaskCount > 0 {
          figure("終えたタスク", "\(statistics.completedTaskCount)件")
        }
      }
      MemoraRowDivider()
    }
  }

  private func figure(_ label: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(label)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(value)
        .memoraCalmTitle(22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
