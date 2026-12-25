import SwiftUI

/// One coming calendar event in the Files screen's row: a date tile, when it
/// starts, and its title.
struct UpcomingEventCard: View {
  var meeting: UpcomingMeeting
  var destinationName: String?
  @ScaledMetric(relativeTo: .title2) private var dateTileWidth = 52.0
  @ScaledMetric(relativeTo: .title2) private var dateTileHeight = 56.0

  var body: some View {
    HStack(spacing: 14) {
      dateTile

      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 6) {
          Text(meeting.start, format: .dateTime.month().day().weekday().hour().minute())
            .font(.subheadline)
            .foregroundStyle(.secondary)
          if meeting.isOnline {
            Label("Web会議", icon: .video)
              .labelStyle(.iconOnly)
              .font(MemoraTypography.metadata.weight(.semibold))
              .foregroundStyle(.secondary)
          }
        }
        Text(meeting.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(.primary)
          .lineLimit(2)
        if !meeting.attendees.isEmpty {
          Text(meeting.attendees.joined(separator: "、"))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        if let destinationName {
          Label(destinationName, icon: .folder)
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }

      Spacer(minLength: 0)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
    .memoraCard()
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var dateTile: some View {
    Text(Calendar.current.component(.day, from: meeting.start), format: .number.grouping(.never))
      .font(MemoraTypography.editorialTitle.monospacedDigit())
      .foregroundStyle(.primary)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(width: dateTileWidth)
      .frame(minHeight: dateTileHeight)
      .background(MemoraPalette.card)
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .accessibilityHidden(true)
  }
}
