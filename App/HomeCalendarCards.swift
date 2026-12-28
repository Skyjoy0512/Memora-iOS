import SwiftUI

/// One compact calendar event on Home: date tile, title, time and the one
/// recording action. The whole card opens the recording method sheet.
struct HomeCalendarEventCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var meeting: UpcomingMeeting
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.md) {
        CalendarDateTile(date: meeting.start)
          .memoraCircled(HomeCalendarFormat.proximityText(meeting) != nil)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(meeting.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Text(HomeCalendarFormat.timingText(meeting))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        Text("録音")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.actionLabel)
          .lineLimit(1)
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: MemoraSpacing.group)
          .background(MemoraPalette.action, in: Capsule())
      }
      .padding(.horizontal, MemoraSpacing.md)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .stroke(MemoraPalette.calendarCardBorder, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(meeting.title)、\(HomeCalendarFormat.timingText(meeting))、録音")
    .accessibilityHint("録音方法を選びます")
  }
}

/// The card before the calendar is connected: one drawing, the promise and the
/// one button to begin. Closing it keeps it off Home from then on.
struct CalendarConnectCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var onConnect: () -> Void
  var onDismiss: () -> Void

  var body: some View {
    ZStack(alignment: .topTrailing) {
      Button(action: onConnect) {
        Group {
          if typeSize.isAccessibilitySize {
            copy
          } else {
            HStack(alignment: .center, spacing: MemoraSpacing.lg) {
              artwork
              copy
              Spacer(minLength: 0)
            }
          }
        }
        .padding(.leading, MemoraSpacing.lg)
        .padding(.trailing, MemoraSpacing.xxl)
        .padding(.vertical, typeSize.isAccessibilitySize ? MemoraSpacing.md : MemoraSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .leading)
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("予定から、すぐ録音。つなぐ")
      .accessibilityHint("カレンダー連携の案内を開きます")

      Button(action: onDismiss) {
        Image(icon: .xmark, size: 18)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .padding(.top, MemoraSpacing.xxs)
      .padding(.trailing, MemoraSpacing.xxs)
      .accessibilityLabel("予定の案内を閉じる")
      .accessibilityHint("もうホームに出しません")
    }
  }

  private var artwork: some View {
    MemoraLivingIllustration(illustration: .link, width: 116)
      .frame(width: 116, height: 87)
      .accessibilityHidden(true)
  }

  private var copy: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("予定から、すぐ録音")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Text("次の会議をホームに出せます")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Text("つなぐ")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.actionLabel)
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: MemoraSpacing.group)
        .background(MemoraPalette.action, in: Capsule())
        .padding(.top, MemoraSpacing.xs)
    }
  }
}

/// A day with nothing else on the calendar. The next known event is the only
/// second line and is left out when there is none.
struct HomeCalendarNoEventRow: View {
  var next: UpcomingMeeting?

  var body: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      CalendarDateTile(date: .now)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text("今日はもう予定がありません")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        if let next {
          Text(HomeCalendarFormat.nextText(next))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, MemoraSpacing.xs)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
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
        .font(.system(size: 10, weight: .medium)) // unslop-anything-ignore fixed-text-size
        .foregroundStyle(MemoraPalette.calendarMonth)
      Text(day)
        .font(.system(size: 20)) // unslop-anything-ignore fixed-text-size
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
  /// The compact 24-hour range on Home: 13:00〜14:00.
  static func timeRange(_ meeting: UpcomingMeeting) -> String {
    "\(MemoraFormat.meetingTime(meeting.start))〜\(MemoraFormat.meetingTime(meeting.end))"
  }

  /// The main Home card reads as a start time and length.
  static func durationText(_ meeting: UpcomingMeeting) -> String {
    let duration = meeting.end.timeIntervalSince(meeting.start)
    return "\(MemoraFormat.meetingTime(meeting.start)) · \(MemoraFormat.durationLabel(duration))"
  }

  /// Within the last hour before the start, or while it is running, the time
  /// line says where the meeting is. Before that it stays quiet.
  static func proximityText(_ meeting: UpcomingMeeting, now: Date = .now) -> String? {
    if now >= meeting.start {
      return now < meeting.end ? "いま" : nil
    }
    let seconds = meeting.start.timeIntervalSince(now)
    guard seconds < 60 * 60 else { return nil }
    return "あと\(max(1, Int(ceil(seconds / 60))))分"
  }

  static func timingText(_ meeting: UpcomingMeeting, now: Date = .now) -> String {
    let base = durationText(meeting)
    guard let proximity = proximityText(meeting, now: now) else { return base }
    return "\(base) · \(proximity)"
  }

  /// `次は 12/28(月) 10:00 週の打ち合わせ`.
  static func nextText(_ meeting: UpcomingMeeting) -> String {
    "次は \(nextDateFormatter.string(from: meeting.start)) \(MemoraFormat.meetingTime(meeting.start)) \(meeting.title)"
  }

  private static let nextDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M/d(E)"
    return formatter
  }()
}
