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
      HStack(spacing: 8) {
        CalendarDateTile(date: meeting.start)
        VStack(alignment: .leading, spacing: 2) {
          Text(meeting.title)
            .memoraFont(16, weight: .semibold)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
          Text(HomeCalendarFormat.timeRange(meeting))
            .memoraFont(12)
            .foregroundStyle(MemoraPalette.textPrimary.opacity(0.72))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 9)
      .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(MemoraPalette.calendarCardBorder, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
      : AnyLayout(HStackLayout(spacing: 8))
    Button(action: action) {
      layout {
        HStack(spacing: 8) {
          CalendarDateTile(date: .now)
          Text("カレンダーを連携する")
            .memoraFont(16)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(isAccessibility ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        Text("連携する")
          .memoraFont(14, weight: .medium)
          .foregroundStyle(MemoraPalette.actionLabel)
          .lineLimit(1)
          .padding(.horizontal, 14)
          .padding(.vertical, 7)
          .frame(maxWidth: isAccessibility ? .infinity : nil, minHeight: 33)
          .background(MemoraPalette.action, in: Capsule())
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 9)
      .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(MemoraPalette.calendarCardBorder, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    .accessibilityHidden(true)
  }
}

enum HomeCalendarFormat {
  /// The compact 24-hour range on Home: 13:00-14:00. The meeting sheet keeps
  /// its wider, localised en dash form.
  static func timeRange(_ meeting: UpcomingMeeting) -> String {
    func time(_ date: Date) -> String {
      date.formatted(Date.FormatStyle(date: .omitted, time: .shortened)
        .locale(Locale(identifier: "en_GB")))
    }
    return "\(time(meeting.start))-\(time(meeting.end))"
  }
}
