import SwiftUI

/// The compact meeting-note row from Home `57:1810`. It deliberately has no
/// leading source icon or trailing chevron; the whole row opens the record and
/// keeps the existing swipe/context actions from `HomeView`.
struct HomeMeetingNoteRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: Meeting
  var folderName: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(meeting.title)
        .memoraFont(16, weight: .medium)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineSpacing(4)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)

      Text(timeAndDuration)
        .memoraFont(13)
        .foregroundStyle(.secondary)

      if let folderName, !folderName.isEmpty {
        HStack(spacing: 5) {
          Image(icon: .folder, size: 14)
          Text(folderName)
            .memoraFont(12)
            .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.top, 5)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 10)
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
