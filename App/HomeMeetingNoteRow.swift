import SwiftUI

/// The compact meeting-note row from Home: the title and one quiet metadata
/// line (time · length · folder) separated only by a hairline, with no leading
/// source icon or trailing chevron. The whole row opens the record and keeps
/// the existing swipe/context actions from `HomeView`.
struct HomeMeetingNoteRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: Meeting
  var folderName: String?

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(meeting.displayTitle)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)

      let metadataLayout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xxs))
        : AnyLayout(HStackLayout(spacing: MemoraSpacing.xs))
      metadataLayout {
        Text(timeAndDuration)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        if let folderName, !folderName.isEmpty {
          HStack(spacing: MemoraSpacing.xxs) {
            Text("·")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            Image(icon: .folder, size: MemoraIconMetrics.accessory)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text(folderName).lineLimit(1)
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        }
        if meeting.status != .ready {
          MeetingStatusLabel(status: meeting.status)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, MemoraSpacing.md)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("開きます")
  }

  private var timeAndDuration: String {
    var parts = [MemoraFormat.meetingTime(meeting.createdAt)]
    if meeting.duration > 0 {
      parts.append(MemoraFormat.durationLabel(meeting.duration))
    }
    return parts.joined(separator: " · ")
  }
}
