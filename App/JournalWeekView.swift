import EventKit
import SwiftUI

/// One week as seven quiet rows: each day's line, its date and the one thing
/// that names the day. The week closes with a few sentences built from the
/// same records.
struct JournalWeekView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase

  var selectedDate: Date
  var onOpenDay: (Date) -> Void
  var onChangeWeek: (Date) -> Void = { _ in }

  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.hiddenIDsKey) private var hiddenIDsValue = ""
  @AppStorage("memora.journal.calendarIDs") private var selectedCalendarIDs = ""

  @State private var weekEvents: [Date: [JournalCalendarEvent]] = [:]
  @State private var calendarRefresh = 0

  private let calendar = Calendar.current

  private var hiddenIDs: Set<String> { JournalPreferences.ids(from: hiddenIDsValue) }

  private var days: [Date] {
    let start = startOfWeek(containing: selectedDate)
    return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
  }

  private var calendarKey: String {
    "\(startOfWeek(containing: selectedDate).timeIntervalSince1970)-\(includeCalendar)-\(selectedCalendarIDs)-\(calendarRefresh)"
  }

  var body: some View {
    let now = Date.now
    // The rows run Monday to Sunday. The sentence below must cover the same
    // seven days, whichever day the calendar calls the first.
    let firstDay = startOfWeek(containing: selectedDate)
    let period = ReviewPeriod(start: firstDay, end: calendar.date(byAdding: .day, value: 7, to: firstDay) ?? firstDay)
    let visible = JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.ownTasks,
      events: weekEvents.values.flatMap { $0 },
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let summary = JournalRecapWriter.weekSummary(
      period: period,
      meetings: visible.meetings,
      tasks: visible.tasks,
      entries: visible.entries,
      spaces: model.spaces,
      people: model.people,
      now: now,
      calendar: calendar
    )
    let visibleEventIDs = Set(visible.events.map(\.id))
    let visibleDays = days.filter { day in
      if calendar.isDateInToday(day) || calendar.isDate(day, inSameDayAs: selectedDate) { return true }
      if includeCalendar,
         (weekEvents[calendar.startOfDay(for: day)] ?? []).contains(where: { visibleEventIDs.contains($0.id) }) {
        return true
      }
      if visible.entries.contains(where: { calendar.isDate($0.occurredAt, inSameDayAs: day) }) { return true }
      if visible.meetings.contains(where: { calendar.isDate($0.createdAt, inSameDayAs: day) }) { return true }
      if visible.tasks.contains(where: {
        $0.isCompleted && $0.completedAt.map { calendar.isDate($0, inSameDayAs: day) } == true
      }) { return true }
      return false
    }
    VStack(alignment: .leading, spacing: 0) {
      weekHeader(firstDay)
        .memoraEnter()

      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(visibleDays.enumerated()), id: \.element) { index, day in
          if index > 0 {
            MemoraRowDivider()
              .padding(.horizontal, MemoraSpacing.lg)
          }
          weekRow(day, now: now)
        }
      }

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("この週のこと")
          .font(MemoraTypography.fact)
          .foregroundStyle(.memoraQuiet)
          .accessibilityAddTraits(.isHeader)
        Text(summary)
          .memoraCalmTitle(20)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(MemoraSpacing.xl)
      .frame(maxWidth: .infinity, alignment: .leading)
      .memoraTone(.suna)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.lg)
      .memoraEnter()
    }
    .task(id: calendarKey) {
      await loadWeekEvents()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { calendarRefresh += 1 }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
      calendarRefresh += 1
    }
  }

  private func weekHeader(_ firstDay: Date) -> some View {
    let lastDay = calendar.date(byAdding: .day, value: 6, to: firstDay) ?? firstDay
    let isCurrent = startOfWeek(containing: .now) == firstDay
    return HStack(spacing: 0) {
      MemoraIconButton("前の週", icon: .chevronLeft) { changeWeek(by: -1) }
      Spacer(minLength: 0)
      Text(isCurrent ? "今週" : "\(MemoraFormat.shortDate(firstDay)) – \(MemoraFormat.shortDate(lastDay))")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .contentTransition(.opacity)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("journal.week.title")
      Spacer(minLength: 0)
      MemoraIconButton("次の週", icon: .chevronRight) { changeWeek(by: 1) }
        .disabled(isCurrent)
        .opacity(isCurrent ? 0.3 : 1)
    }
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.top, MemoraSpacing.sm)
  }

  /// Another week opens on the same weekday; this week opens on today.
  private func changeWeek(by weeks: Int) {
    guard let date = calendar.date(byAdding: .day, value: weeks * 7, to: selectedDate) else { return }
    let isCurrent = startOfWeek(containing: date) == startOfWeek(containing: .now)
    InteractionFeedback.shared.send(.selection)
    onChangeWeek(isCurrent ? calendar.startOfDay(for: .now) : date)
  }

  private func weekRow(_ day: Date, now: Date) -> some View {
    let dayStart = calendar.startOfDay(for: day)
    let events = weekEvents[dayStart] ?? []
    let digest = JournalDigest.build(
      day: day,
      events: events,
      entries: model.lifeLogEntries,
      meetings: model.meetings,
      tasks: model.ownTasks,
      now: now,
      calendar: calendar,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let talks = JournalDigest.timedTalks(from: digest.items, model: model, day: day, now: now, calendar: calendar)
    let plan = JournalDayLinePlan.weekDay(talks: talks, length: 270, loop: 7.5)
    let faces = JournalDigest.faces(for: digest.items, model: model, limit: 3)
    let title = dayTitle(day: day, digest: digest)

    return Button {
      onOpenDay(dayStart)
    } label: {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text(MemoraFormat.weekdaySymbol(day))
              .font(MemoraTypography.caption)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text(verbatim: "\(calendar.component(.day, from: day))")
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
          Text(title)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          if !faces.isEmpty {
            HStack(spacing: MemoraSpacing.xs) {
              ForEach(faces) { face in
                PersonAvatar(name: face.name, size: 22, photoData: face.photoData)
              }
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      } else {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(MemoraFormat.weekdaySymbol(day))
              .font(MemoraTypography.caption)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: 46, alignment: .leading)
            Text(verbatim: "\(calendar.component(.day, from: day))")
              .font(MemoraTypography.sectionHeading)
              .fontWeight(.regular)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 46, alignment: .leading)
          }
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            MemoraDayLine(
              segments: plan.segments.isEmpty ? [.init(kind: .quiet, length: 270)] : plan.segments,
              axis: .horizontal,
              lineWidth: 2.2,
              isWritten: false
            )
            .frame(width: 270, height: 30)
            HStack(alignment: .center, spacing: MemoraSpacing.sm) {
              Text(title)
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textPrimary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
              if !faces.isEmpty {
                HStack(spacing: MemoraSpacing.xxs) {
                  ForEach(faces) { face in
                    PersonAvatar(name: face.name, size: 22, photoData: face.photoData)
                  }
                }
                .accessibilityHidden(true)
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.vertical, MemoraSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(weekAccessibilityLabel(day: day, title: title, faces: faces.count))
    .accessibilityHint("この日を開きます")
  }

  private func dayTitle(day: Date, digest: JournalDigest) -> String {
    if calendar.isDateInToday(day) { return "今日" }
    let visible = digest.items.filter {
      if case .nowMarker = $0 { return false }
      return true
    }
    if visible.count == 1, let only = visible.first {
      return itemTitle(only)
    }
    if visible.isEmpty {
      if let allDay = digest.allDayEvents.first { return allDay.title }
      return "記録なし"
    }
    let highlights = visible.compactMap { highlight(for: $0) }
    return JournalRecapWriter.heading(items: highlights, isToday: false)
  }

  private func highlight(for item: JournalTimelineItem) -> JournalRecapHighlight? {
    let now = Date.now
    switch item {
    case .record(let meeting):
      return JournalRecapHighlight(id: meeting.id, date: meeting.createdAt, kind: .record,
        title: meeting.displayTitle, summary: JournalRecapWriter.excerpt(meeting.shortSummaryPreview))
    case .calendarEvent(let event):
      return JournalRecapHighlight(id: UUID(), date: event.start, kind: .event,
        title: event.title, summary: "")
    case .entry(let entry):
      return JournalRecapHighlight(id: entry.id, date: entry.occurredAt, kind: .init(entry.kind),
        title: entry.title, summary: JournalRecapWriter.excerpt(entry.summary))
    case .completedTask(let task):
      return JournalRecapHighlight(id: task.id, date: task.completedAt ?? now, kind: .completedTask,
        title: task.title, summary: "")
    default:
      return nil
    }
  }

  private func itemTitle(_ item: JournalTimelineItem) -> String {
    switch item {
    case .record(let meeting):
      return meeting.displayTitle
    case .calendarEvent(let event):
      return event.title
    case .entry(let entry):
      return entry.title
    case .completedTask(let task):
      return task.title
    case .movement(let movement):
      let stations = movement.entries.map { JournalMovementSheet.stationName(from: $0.title) }
      return stations.isEmpty ? "移動" : stations.joined(separator: " → ")
    case .nowMarker:
      return "今日"
    }
  }

  private func weekAccessibilityLabel(day: Date, title: String, faces: Int) -> String {
    var parts = [MemoraFormat.longDate(day), title]
    if faces > 0 { parts.append("\(faces)人の顔") }
    return parts.joined(separator: "、")
  }

  @MainActor
  private func loadWeekEvents() async {
    guard includeCalendar, CalendarService.access == .granted else {
      weekEvents = [:]
      return
    }
    let ids = JournalDigest.calendarIdentifiers(selectedCalendarIDs)
    var loaded: [Date: [JournalCalendarEvent]] = [:]
    for day in days {
      let events = await CalendarService.events(on: day, calendarIdentifiers: ids)
      guard !Task.isCancelled else { return }
      if !events.isEmpty {
        loaded[calendar.startOfDay(for: day)] = events
      }
    }
    weekEvents = loaded
  }

  private func startOfWeek(containing date: Date) -> Date {
    let day = calendar.startOfDay(for: date)
    let weekday = calendar.component(.weekday, from: day)
    let offset = (weekday - 2 + 7) % 7
    return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
  }
}
