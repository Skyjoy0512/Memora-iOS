import SwiftUI

/// The compact meeting-note row from Home `57:1810`. It deliberately has no
/// leading source icon or trailing chevron; the whole row opens the record and
/// keeps the existing swipe/context actions from `HomeView`.
struct HomeMeetingNoteRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: Meeting
  var folderName: String?

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(meeting.title)
        .font(MemoraTypography.body.weight(.medium))
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineSpacing(MemoraSpacing.xs)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)

      let metadataLayout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xxs))
        : AnyLayout(HStackLayout(spacing: MemoraSpacing.sm))
      metadataLayout {
        Text(timeAndDuration)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        if meeting.status != .ready {
          MeetingStatusLabel(status: meeting.status)
        }
      }

      if let folderName, !folderName.isEmpty {
        HStack(spacing: MemoraSpacing.xs) {
          Image(icon: .folder, size: MemoraIconMetrics.accessory)
          Text(folderName)
            .font(MemoraTypography.metadata)
            .lineLimit(1)
        }
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.top, MemoraSpacing.xxs)
      }
    }
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
    .padding(.vertical, MemoraSpacing.sm)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("開きます")
  }

  private var timeAndDuration: String {
    var parts = [MemoraFormat.meetingTime(meeting.createdAt)]
    if meeting.duration > 0 {
      parts.append(MemoraFormat.durationLabel(meeting.duration))
    }
    return parts.joined(separator: "  ·  ")
  }
}
