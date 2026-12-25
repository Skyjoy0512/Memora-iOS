import SwiftUI

/// One compact calendar event on Home: date tile, title and time. It is the
/// same row whether the calendar is connected or the person is being invited to
/// connect it; only the trailing action differs.
struct HomeCalendarEventCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: UpcomingMeeting
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.sm) {
        CalendarDateTile(date: meeting.start)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(meeting.title)
            .font(MemoraTypography.body.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
          Text(HomeCalendarFormat.timeRange(meeting))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.horizontal, MemoraSpacing.sm)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .stroke(MemoraPalette.calendarCardBorder, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(meeting.title)、\(HomeCalendarFormat.timeRange(meeting))")
    .accessibilityHint("録音方法を選びます")
  }
}

/// The empty state that invites the person to connect their calendar. The day
/// comes from today, never from the design's fixed sample date.
struct CalendarConnectCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var action: () -> Void

  var body: some View {
    let isAccessibility = typeSize.isAccessibilitySize
    let layout = isAccessibility
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.md))
      : AnyLayout(HStackLayout(spacing: MemoraSpacing.sm))
    Button(action: action) {
      layout {
        HStack(spacing: MemoraSpacing.sm) {
          CalendarDateTile(date: .now)
          Text("カレンダーを連携する")
            .font(MemoraTypography.body.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(isAccessibility ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        Text("連携する")
          .font(MemoraTypography.body.weight(.medium))
          .foregroundStyle(MemoraPalette.actionLabel)
          .lineLimit(1)
          .padding(.horizontal, MemoraSpacing.md)
          .padding(.vertical, MemoraSpacing.xs)
          .frame(maxWidth: isAccessibility ? .infinity : nil, minHeight: MemoraSpacing.touchTarget)
          .background(MemoraPalette.action, in: Capsule())
      }
      .padding(.horizontal, MemoraSpacing.sm)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .stroke(MemoraPalette.calendarCardBorder, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel("カレンダーを連携する")
    .accessibilityHint("カレンダー連携の案内を開きます")
  }
}

/// The 42 pt calendar tile. The month is English and functional red, as in the
/// approved design; the day is the real day of the event.
struct CalendarDateTile: View {
  var date: Date

  private var month: String {
    date.formatted(Date.FormatStyle().month(.abbreviated)
      .locale(Locale(identifier: "en_US")))
      .uppercased()
  }

  private var day: String {
    date.formatted(Date.FormatStyle().day()
      .locale(Locale(identifier: "en_US")))
  }

  var body: some View {
    VStack(spacing: 0) {
      // The date tile is a fixed 42 pt object, not body copy. Its text must fit
      // the tile instead of growing out of it.
      Text(month)
        .font(.system(size: 8, weight: .medium)) // unslop-anything-ignore fixed-text-size
        .foregroundStyle(MemoraPalette.calendarMonth)
      Text(day)
        .font(.system(size: 18)) // unslop-anything-ignore fixed-text-size
        .foregroundStyle(MemoraPalette.textPrimary)
        .monospacedDigit()
    }
    .frame(width: 42, height: 42)
    .background(MemoraPalette.calendarTile,
                in: RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous))
    .accessibilityHidden(true)
  }
}

enum HomeCalendarFormat {
  /// The compact 24-hour range on Home: 13:00-14:00. The meeting sheet keeps
  /// its wider, localised en dash form.
  static func timeRange(_ meeting: UpcomingMeeting) -> String {
    "\(MemoraFormat.meetingTime(meeting.start))-\(MemoraFormat.meetingTime(meeting.end))"
  }
}
