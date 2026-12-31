import SwiftUI

/// The next event on Home for today: its name large on the colour of the
/// folder it will be filed in, the time, and the one recording action.
struct HomeCalendarEventCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meeting: UpcomingMeeting
  var tone: MemoraTone = .suna
  var symbol: String?
  /// "前回から": empty for a first meeting, which keeps the old, shorter card.
  var briefLines: [String] = []
  var action: () -> Void

  var body: some View {
    TimelineView(.periodic(from: .now, by: 30)) { context in
      let now = context.date
      let started = now >= meeting.start
      let fill = fillFraction(at: now)
      Button(action: action) {
        card(now: now, started: started, fill: fill)
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(meeting.title)、\(HomeCalendarFormat.timingText(meeting, now: now))、\(briefLines.isEmpty ? "" : "前回から、" + briefLines.joined(separator: "、") + "、")\(started ? "録音を始める" : "録音")")
      .accessibilityHint("録音方法を選びます")
    }
  }

  private var brief: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("前回から")
        .font(MemoraTypography.secondary)
        .foregroundStyle(.memoraQuiet)
      ForEach(briefLines, id: \.self) { line in
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
          Text("・").accessibilityHidden(true)
          Text(line)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(MemoraTypography.body)
      }
    }
    .multilineTextAlignment(.leading)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.top, MemoraSpacing.lg)
  }

  private func fillFraction(at now: Date) -> Double {
    let seconds = meeting.start.timeIntervalSince(now)
    guard seconds > 0, seconds < 30 * 60 else { return seconds <= 0 ? 1.05 : 0 }
    return 1.05 * (1 - seconds / (30 * 60))
  }

  private func card(now: Date, started: Bool, fill: Double) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(meeting.title)
        .memoraCalmTitle(30)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .minimumScaleFactor(0.7)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Text(HomeCalendarFormat.timingText(meeting, now: now))
        .font(MemoraTypography.secondary)
        .foregroundStyle(.memoraQuiet)
        .monospacedDigit()

      if !briefLines.isEmpty { brief }

      Spacer(minLength: MemoraSpacing.lg)

      HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
        if let symbol {
          MemoraFolderGlyph(symbol: FolderIcon.resolve(symbol).rawValue, size: briefLines.isEmpty ? 58 : 40)
        } else {
          Image(icon: .calendar, size: briefLines.isEmpty ? 52 : 36)
            .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        Text(started ? "録音を始める" : "録音")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.actionLabel)
          .lineLimit(1)
          .padding(.horizontal, MemoraSpacing.xl)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .background(MemoraPalette.action, in: Capsule())
          .contentTransition(.opacity)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: started)
      }
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
    .background(alignment: .bottom) {
      GeometryReader { geometry in
        VStack(spacing: 0) {
          Spacer(minLength: 0)
          Rectangle()
            .fill(tone.ink(isDark: colorScheme == .dark).text.opacity(0.12))
            .frame(height: geometry.size.height * CGFloat(min(1.05, max(0, fill))))
        }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraTone(tone)
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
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
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("予定から、すぐ録音")
            .memoraCalmTitle(26)
            .multilineTextAlignment(.leading)
            .padding(.trailing, MemoraSpacing.section)
          Text("次の会議を、ここに出せます。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
            .multilineTextAlignment(.leading)
          HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
            if !typeSize.isAccessibilitySize { artwork }
            Spacer(minLength: 0)
            Text("つなぐ")
              .font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.actionLabel)
              .padding(.horizontal, MemoraSpacing.xl)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .background(MemoraPalette.action, in: Capsule())
          }
          .padding(.top, MemoraSpacing.sm)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(MemoraSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraTone(.suna)
        .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("予定から、すぐ録音。つなぐ")
      .accessibilityHint("カレンダー連携の案内を開きます")

      Button(action: onDismiss) {
        Image(icon: .xmark, size: 18)
          .foregroundStyle(.memoraQuiet)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
          .memoraToneContents(.suna)
      }
      .buttonStyle(.plain)
      .padding(.top, MemoraSpacing.sm)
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
}

/// The calendar's non-event states. One sand card, one looping day drawing
/// chosen by the current clock, and only the useful action.
struct HomeCalendarDayCard: View {
  enum Kind {
    case next(UpcomingMeeting)
    case ended(count: Int, duration: TimeInterval, ownTasks: Int, next: UpcomingMeeting?)
    case freeDay(next: UpcomingMeeting?)
    case dayOff
  }

  @Environment(\.dynamicTypeSize) private var typeSize
  var kind: Kind
  var now: Date
  var onPrepare: (UpcomingMeeting) -> Void
  var onRecord: () -> Void

  var body: some View {
    let content = content()
    // With no button the drawing sits beside the lines, so the card does not
    // grow an empty band under the text.
    let overlaysDrawing = content.actionTitle == nil && !typeSize.isAccessibilitySize
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(content.eyebrow)
        .font(MemoraTypography.fact)
        .foregroundStyle(.memoraQuiet)
      Text(content.title)
        .memoraCalmTitle(30)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .minimumScaleFactor(0.7)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      if let message = content.message, !message.isEmpty {
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let next = content.next {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text("次は \(HomeCalendarFormat.nextDateText(next))")
            .font(MemoraTypography.fact)
            .foregroundStyle(.memoraQuiet)
          if content.showsNextTitle {
            Text(next.title)
              .font(MemoraTypography.fact)
              .foregroundStyle(.memoraQuiet)
              .lineLimit(2)
          }
        }
        .padding(.trailing, overlaysDrawing ? Self.drawingWidth + MemoraSpacing.sm : 0)
      }

      if !overlaysDrawing {
        Spacer(minLength: MemoraSpacing.md)

        HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
          if let actionTitle = content.actionTitle {
            Button(actionTitle) {
              InteractionFeedback.shared.send(.tap)
              content.action?()
            }
            .buttonStyle(MemoraButtonStyle(height: 44, fillsWidth: false))
          }
          Spacer(minLength: 0)
          drawing(content.drawing)
        }
      }
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
    .overlay(alignment: .bottomTrailing) {
      if overlaysDrawing { drawing(content.drawing).padding(MemoraSpacing.xl) }
    }
    .memoraTone(.suna)
    .accessibilityElement(children: .contain)
  }

  private static let drawingWidth: CGFloat = 124

  private func drawing(_ name: String) -> some View {
    MemoraLoopingDrawing(name: name)
      .frame(width: Self.drawingWidth)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }

  private struct Content {
    var eyebrow: String
    var title: String
    var message: String?
    var next: UpcomingMeeting?
    var showsNextTitle = true
    var actionTitle: String?
    var action: (() -> Void)?
    var drawing: String
  }

  private func content() -> Content {
    let calendar = Calendar.current
    let drawing = HomeCalendarDayDrawing.name(at: now, calendar: calendar)
    switch kind {
    case .next(let meeting):
      let day = HomeCalendarFormat.relativeDay(meeting.start, now: now, calendar: calendar)
      let duration = MemoraFormat.durationLabel(max(0, meeting.end.timeIntervalSince(meeting.start)))
      return Content(eyebrow: "次の予定",
        title: "\(day) \(MemoraFormat.meetingTime(meeting.start))",
        message: "\(meeting.title) · \(duration)",
        next: nil,
        actionTitle: "準備を見る",
        action: { onPrepare(meeting) },
        drawing: drawing)
    case .ended(let count, let duration, let ownTasks, let next):
      var lines: [String] = []
      if ownTasks > 0 { lines.append("自分の宿題が\(ownTasks)つ") }
      return Content(eyebrow: "今日の会議は終わりました",
        title: "\(count)件 · \(MemoraFormat.durationLabel(duration))",
        message: lines.joined(separator: "\n"),
        next: next,
        actionTitle: nil,
        action: nil,
        drawing: drawing)
    case .freeDay(let next):
      return Content(eyebrow: HomeCalendarFormat.fullDay(now),
        title: "予定のない日",
        message: next == nil ? "予定は入っていません" : nil,
        next: next,
        showsNextTitle: false,
        actionTitle: "録音",
        action: onRecord,
        drawing: drawing)
    case .dayOff:
      return Content(eyebrow: HomeCalendarFormat.fullDay(now),
        title: "お休み",
        message: "今週はもう予定がありません",
        next: nil,
        actionTitle: nil,
        action: nil,
        drawing: "day-off")
    }
  }
}

enum HomeCalendarDayDrawing {
  static func name(at date: Date, calendar: Calendar = .current) -> String {
    let hour = calendar.component(.hour, from: date)
    switch hour {
    case 4..<10: return "day-morning"
    case 10..<16: return "day-noon"
    case 16..<19: return "day-evening"
    default: return "day-night"
    }
  }
}

/// Compatibility wrapper for any caller that only needs the simple row.
struct HomeCalendarNoEventRow: View {
  var next: UpcomingMeeting?

  var body: some View {
    HomeCalendarDayCard(kind: .freeDay(next: next), now: .now, onPrepare: { _ in }, onRecord: {})
      .padding(.horizontal, MemoraSpacing.xs)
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
      Text(month)
        .font(.system(size: 10, weight: .medium)) // unslop-anything-ignore fixed-text-size
        .foregroundStyle(MemoraPalette.calendarMonth)
      Text(day)
        .font(.system(size: 18, weight: .semibold)) // unslop-anything-ignore fixed-text-size
        .foregroundStyle(MemoraPalette.textPrimary)
    }
    .frame(width: 42, height: 42)
    .background(MemoraPalette.calendarTile,
                in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
    .accessibilityHidden(true)
  }
}

enum HomeCalendarFormat {
  static func timeRange(_ meeting: UpcomingMeeting) -> String {
    "\(MemoraFormat.meetingTime(meeting.start))〜\(MemoraFormat.meetingTime(meeting.end))"
  }

  static func durationText(_ meeting: UpcomingMeeting) -> String {
    let duration = meeting.end.timeIntervalSince(meeting.start)
    return "\(MemoraFormat.meetingTime(meeting.start)) · \(MemoraFormat.durationLabel(duration))"
  }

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

  static func nextDateText(_ meeting: UpcomingMeeting) -> String {
    "\(nextDateFormatter.string(from: meeting.start)) \(MemoraFormat.meetingTime(meeting.start))"
  }

  static func nextText(_ meeting: UpcomingMeeting) -> String {
    "次は \(nextDateText(meeting)) \(meeting.title)"
  }

  static func relativeDay(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
    if calendar.isDate(date, inSameDayAs: now) { return "今日" }
    if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
       calendar.isDate(date, inSameDayAs: tomorrow) { return "明日" }
    return nextDateFormatter.string(from: date)
  }

  static func fullDay(_ date: Date) -> String {
    fullDayFormatter.string(from: date)
  }

  private static let nextDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M/d(E)"
    return formatter
  }()

  private static let fullDayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M月d日（E）"
    return formatter
  }()
}
