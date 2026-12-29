import EventKit
import SwiftUI
import UIKit

/// One month of small tiles: a day with meetings takes its folder's colour, a
/// day with only a photo shows it, the chosen day has a thin ring, and the people spoken with
/// most that month are counted below without inventing anyone.
struct JournalMonthView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase

  var selectedDate: Date
  var selectionNamespace: Namespace.ID
  var onOpenDay: (Date) -> Void

  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.hiddenIDsKey) private var hiddenIDsValue = ""
  @AppStorage("memora.journal.calendarIDs") private var selectedCalendarIDs = ""

  @State private var displayedMonth: Date
  @State private var monthEvents: [Date: [JournalCalendarEvent]] = [:]
  @State private var calendarRefresh = 0

  private let calendar = Calendar.current
  private let weekdayLabels = ["月", "火", "水", "木", "金", "土", "日"]

  init(selectedDate: Date, selectionNamespace: Namespace.ID, onOpenDay: @escaping (Date) -> Void) {
    self.selectedDate = selectedDate
    self.selectionNamespace = selectionNamespace
    self.onOpenDay = onOpenDay
    let calendar = Calendar.current
    let parts = calendar.dateComponents([.year, .month], from: selectedDate)
    let start = calendar.date(from: parts) ?? calendar.startOfDay(for: selectedDate)
    _displayedMonth = State(initialValue: start)
  }

  private var calendarKey: String {
    "\(displayedMonth.timeIntervalSince1970)-\(includeCalendar)-\(selectedCalendarIDs)-\(calendarRefresh)"
  }

  private var hiddenIDs: Set<String> { JournalPreferences.ids(from: hiddenIDsValue) }

  private var monthDays: [Date] {
    guard let range = calendar.range(of: .day, in: .month, for: displayedMonth) else { return [] }
    return range.compactMap { day in
      calendar.date(byAdding: .day, value: day - 1, to: displayedMonth)
    }
  }

  private var leadingBlanks: Int {
    let weekday = calendar.component(.weekday, from: displayedMonth)
    return (weekday - 2 + 7) % 7
  }

  var body: some View {
    let now = Date.now
    let visible = JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.ownTasks,
      events: monthEvents.values.flatMap { $0 },
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let cells: [Date?] = Array(repeating: nil, count: leadingBlanks) + monthDays.map(Optional.some)
    let activity = activityDays(now: now, visible: visible)
    let people = spokenPeople(now: now, meetings: visible.meetings)

    VStack(alignment: .leading, spacing: 0) {
      monthHeader
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xs)

      calendarArea(cells: cells, activity: activity, meetings: visible.meetings, now: now)

      if !people.isEmpty {
        peopleSection(people)
          .padding(.top, MemoraSpacing.section)
          .memoraEnter()
      }
    }
    .task(id: calendarKey) {
      await loadMonthEvents()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { calendarRefresh += 1 }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
      calendarRefresh += 1
    }
  }

  @ViewBuilder
  private func calendarArea(cells: [Date?], activity: Set<Date>, meetings: [Meeting], now: Date) -> some View {
    if typeSize.isAccessibilitySize {
      ScrollView(.horizontal) {
        VStack(spacing: 0) {
          weekdayHeader
            .padding(.top, MemoraSpacing.xs)
          monthGrid(cells: cells, activity: activity, meetings: meetings, now: now)
        }
        .frame(width: MemoraSpacing.readingWidth)
        .padding(.horizontal, MemoraSpacing.screen)
      }
      .scrollIndicators(.hidden)
    } else {
      VStack(spacing: 0) {
        weekdayHeader
          .padding(.top, MemoraSpacing.xs)
        monthGrid(cells: cells, activity: activity, meetings: meetings, now: now)
      }
      .padding(.horizontal, MemoraSpacing.screen)
    }
  }

  private func monthGrid(cells: [Date?], activity: Set<Date>, meetings: [Meeting], now: Date) -> some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7),
      alignment: .center,
      spacing: 0
    ) {
      ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
        if let day {
          dayCell(day, activity: activity, meetings: meetings, now: now)
        } else {
          Color.clear.frame(height: typeSize.isAccessibilitySize ? 96 : 54)
        }
      }
    }
  }

  private var monthHeader: some View {
    HStack(alignment: .center, spacing: 0) {
      Text("\(calendar.component(.month, from: displayedMonth))月")
        .memoraCalmTitle(30)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 0)
      HStack(spacing: 0) {
        MemoraIconButton("前の月", icon: .chevronLeft) {
          changeMonth(by: -1)
        }
        MemoraIconButton("次の月", icon: .chevronRight) {
          changeMonth(by: 1)
        }
      }
    }
  }

  private var weekdayHeader: some View {
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7),
      alignment: .center,
      spacing: 0
    ) {
      ForEach(weekdayLabels, id: \.self) { label in
        Text(label)
          .font(MemoraTypography.caption)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)
      }
    }
  }

  /// A day is a small tile: the photo of the day, or the colour of the folder
  /// that took the most time. A day with nothing stays a plain number.
  private func dayCell(_ day: Date, activity: Set<Date>, meetings: [Meeting], now: Date) -> some View {
    let dayStart = calendar.startOfDay(for: day)
    let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
    let isFuture = dayStart > calendar.startOfDay(for: now)
    let isMarked = activity.contains(dayStart)
    let tone = isMarked ? mainTone(on: dayStart, meetings: meetings) : nil
    let photo = isMarked && tone == nil ? firstPhoto(on: dayStart) : nil
    let side: CGFloat = typeSize.isAccessibilitySize ? 72 : 42

    return Button {
      onOpenDay(dayStart)
    } label: {
      JournalMonthTile(
        day: calendar.component(.day, from: day),
        tone: tone,
        photoName: photo,
        isMarked: isMarked,
        isQuiet: isFuture || !isMarked,
        side: side
      )
      .overlay {
        if isSelected {
          RoundedRectangle(cornerRadius: JournalRadius.monthTile + MemoraSpacing.xs, style: .continuous)
            .strokeBorder(MemoraPalette.textPrimary, lineWidth: 1.5)
            .padding(-MemoraSpacing.xs)
            .matchedGeometryEffect(id: "journal.selectedDay", in: selectionNamespace)
        }
      }
      .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? 96 : 54)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(dayAccessibilityLabel(day, isMarked: isMarked))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private func mainTone(on dayStart: Date, meetings: [Meeting]) -> MemoraTone? {
    var seconds: [MemoraTone: TimeInterval] = [:]
    for meeting in meetings where calendar.isDate(meeting.createdAt, inSameDayAs: dayStart) {
      seconds[model.tone(for: meeting), default: 0] += max(1, meeting.duration)
    }
    return MemoraTone.allCases.max { seconds[$0, default: 0] < seconds[$1, default: 0] }
      .flatMap { seconds[$0] == nil ? nil : $0 }
  }

  private func firstPhoto(on dayStart: Date) -> String? {
    guard includePhotos else { return nil }
    return model.lifeLogEntries.first {
      $0.photoFileName != nil && calendar.isDate($0.occurredAt, inSameDayAs: dayStart)
        && !hiddenIDs.contains("entry-\($0.id.uuidString)")
    }?.photoFileName
  }

  private func dayAccessibilityLabel(_ day: Date, isMarked: Bool) -> String {
    var parts = [MemoraFormat.longDate(day)]
    parts.append(isMarked ? "記録あり" : "記録なし")
    return parts.joined(separator: "、")
  }

  private func peopleSection(_ people: [(person: Person, days: Int)]) -> some View {
    let columns = Array(
      repeating: GridItem(.flexible(), spacing: MemoraSpacing.sm),
      count: typeSize.isAccessibilitySize ? 2 : 4
    )
    return VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Text("よく話した人")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      LazyVGrid(columns: columns, alignment: .center, spacing: MemoraSpacing.lg) {
        ForEach(people, id: \.person.id) { entry in
          Button {
            InteractionFeedback.shared.send(.tap)
            model.journalPath.append(.person(entry.person.id))
          } label: {
            VStack(spacing: MemoraSpacing.xs) {
              PersonAvatar(name: entry.person.name, size: 46, photoData: entry.person.photoData)
              Text(entry.person.name)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
              Text("\(entry.days)日")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityElement(children: .combine)
          .accessibilityLabel("\(entry.person.name)、\(entry.days)日")
          .accessibilityHint("人物を開きます")
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
  }

  private func activityDays(now: Date, visible: JournalDigest.Visible) -> Set<Date> {
    let completedAt = visible.tasks.filter { $0.isCompleted }.compactMap(\.completedAt)
    var recorded = Set(visible.entries.map { calendar.startOfDay(for: $0.occurredAt) })
    for meeting in visible.meetings {
      recorded.insert(calendar.startOfDay(for: meeting.createdAt))
    }
    for event in visible.events {
      let first = calendar.startOfDay(for: event.start)
      let last = calendar.startOfDay(for: event.end.addingTimeInterval(-0.001))
      var day = first
      let final = max(first, last)
      while day <= final {
        recorded.insert(day)
        guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
        day = next
      }
    }
    return JournalActivityDays.build(recordedDays: recorded, completedAt: completedAt, now: now, calendar: calendar)
  }

  private func spokenPeople(now: Date, meetings: [Meeting]) -> [(person: Person, days: Int)] {
    let period = ReviewPeriod(
      start: displayedMonth,
      end: calendar.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
    )
    var daysByPerson: [UUID: Set<Date>] = [:]
    for meeting in meetings where period.contains(meeting.createdAt) && meeting.createdAt <= now {
      guard !SampleContent.isSample(meetingID: meeting.id) else { continue }
      let day = calendar.startOfDay(for: meeting.createdAt)
      for id in meeting.participantIDs ?? [] {
        daysByPerson[id, default: []].insert(day)
      }
    }
    return daysByPerson.compactMap { id, days -> (person: Person, days: Int)? in
      guard let person = model.person(id: id) else { return nil }
      return (person, days.count)
    }
    .sorted { lhs, rhs in
      if lhs.days != rhs.days { return lhs.days > rhs.days }
      if lhs.person.name != rhs.person.name { return lhs.person.name < rhs.person.name }
      return lhs.person.id.uuidString < rhs.person.id.uuidString
    }
    .prefix(4)
    .map { $0 }
  }

  private func changeMonth(by value: Int) {
    guard let next = calendar.date(byAdding: .month, value: value, to: displayedMonth) else { return }
    InteractionFeedback.shared.send(.tap)
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
      displayedMonth = next
    }
  }

  @MainActor
  private func loadMonthEvents() async {
    guard includeCalendar, CalendarService.access == .granted else {
      monthEvents = [:]
      return
    }
    let ids = JournalDigest.calendarIdentifiers(selectedCalendarIDs)
    var loaded: [Date: [JournalCalendarEvent]] = [:]
    for day in monthDays {
      let events = await CalendarService.events(on: day, calendarIdentifiers: ids)
      guard !Task.isCancelled else { return }
      if !events.isEmpty {
        loaded[calendar.startOfDay(for: day)] = events
      }
    }
    monthEvents = loaded
  }
}

private struct JournalMonthTile: View {
  var day: Int
  var tone: MemoraTone?
  var photoName: String?
  var isMarked: Bool
  var isQuiet: Bool
  var side: CGFloat
  @State private var image: UIImage?

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: JournalRadius.monthTile, style: .continuous)
    let number = Text(verbatim: "\(day)")
      .font(MemoraTypography.secondary)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .frame(width: side, height: side)
    Group {
      if let tone {
        number.memoraTone(tone, radius: JournalRadius.monthTile)
      } else if let image {
        number
          .fontWeight(.semibold)
          .foregroundStyle(MemoraPalette.photoLabel)
          .background {
            Image(uiImage: image)
              .resizable()
              .scaledToFill()
              .overlay(MemoraPalette.photoShade)
          }
          .clipShape(shape)
      } else if isMarked {
        number
          .foregroundStyle(MemoraPalette.textPrimary)
          .background(MemoraPalette.selection, in: shape)
      } else {
        number.foregroundStyle(isQuiet ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
      }
    }
    .task(id: photoName) {
      guard let photoName else { image = nil; return }
      image = await MediaImageCache.image(named: photoName, maxPixelSize: 160)
    }
  }
}
