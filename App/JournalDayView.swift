import CoreLocation
import EventKit
import SwiftUI

/// One day on the journal page: the week strip, a vertical day line and the
/// records that already exist at their times. Nothing is created here.
struct JournalDayView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase
  @Binding var selectedDate: Date
  var selectionNamespace: Namespace.ID

  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.hiddenIDsKey) private var hiddenIDsValue = ""
  @AppStorage("memora.journal.calendarIDs") private var selectedCalendarIDs = ""
  @AppStorage(JournalPreferences.startedKey) private var journalStarted = false

  @State private var calendarEvents: [JournalCalendarEvent] = []
  @State private var calendarRefresh = 0
  @State private var timelineHeight: CGFloat = 446
  @State private var slideDirection = 0
  @State private var selectedItem: JournalTimelineItem?
  @State private var selectedEntry: LifeLogEntry?
  @State private var selectedCalendarEvent: JournalCalendarEvent?
  @State private var selectedMovement: JournalMovement?

  private let calendar = Calendar.current
  private let timeColumnWidth: CGFloat = 50
  private let lineColumnWidth: CGFloat = 34
  private let contentGap: CGFloat = 8

  private var hiddenIDs: Set<String> { JournalPreferences.ids(from: hiddenIDsValue) }

  private var calendarKey: String {
    "\(calendar.startOfDay(for: selectedDate).timeIntervalSince1970)-\(includeCalendar)-\(selectedCalendarIDs)-\(calendarRefresh)"
  }

  var body: some View {
    let now = Date.now
    let visible = visibleInputs(events: calendarEvents)
    let digest = JournalDigest.build(
      day: selectedDate,
      events: visible.events,
      entries: visible.entries,
      meetings: visible.meetings,
      tasks: visible.tasks,
      now: now,
      calendar: calendar,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let dayKey = calendar.startOfDay(for: selectedDate).timeIntervalSince1970

    VStack(alignment: .leading, spacing: 0) {
      JournalDayStrip(
        selectedDate: $selectedDate,
        meetings: visible.meetings,
        activityDays: activityDays(now: now, visible: visible),
        selectionNamespace: selectionNamespace
      )
      .padding(.top, MemoraSpacing.sm)

      ZStack {
        dayContent(digest: digest, now: now)
          .id(dayKey)
          .transition(dayTransition)
      }
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: selectedDate)
      .clipped()
      .simultaneousGesture(daySwipe)
    }
    .task(id: calendarKey) {
      await loadCalendarEvents()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { calendarRefresh += 1 }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
      calendarRefresh += 1
    }
    .sheet(item: $selectedItem) { item in
      JournalItemSheet(item: item) { meetingID in
        model.journalPath.append(.meeting(meetingID))
      }
    }
    .sheet(item: $selectedEntry) { entry in
      LifeLogEntryDetailView(entryID: entry.id)
    }
    .sheet(item: $selectedCalendarEvent) { event in
      CalendarEventSheet(event: event)
    }
    .sheet(item: $selectedMovement) { movement in
      JournalMovementSheet(movement: movement)
    }
  }

  private var dayTransition: AnyTransition {
    if reduceMotion { return .opacity }
    if slideDirection == 0 { return .opacity }
    return .asymmetric(
      insertion: .move(edge: slideDirection > 0 ? .trailing : .leading).combined(with: .opacity),
      removal: .move(edge: slideDirection > 0 ? .leading : .trailing).combined(with: .opacity)
    )
  }

  private var daySwipe: some Gesture {
    DragGesture(minimumDistance: 24)
      .onEnded { value in
        let dx = value.translation.width
        let dy = value.translation.height
        guard abs(dx) > 64, abs(dx) > abs(dy) * 1.5 else { return }
        let step = dx < 0 ? 1 : -1
        guard let target = calendar.date(byAdding: .day, value: step, to: selectedDate) else { return }
        InteractionFeedback.shared.send(.selection)
        slideDirection = step
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) {
          selectedDate = calendar.startOfDay(for: target)
        }
      }
  }

  private func visibleInputs(events: [JournalCalendarEvent]) -> JournalDigest.Visible {
    JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.ownTasks,
      events: events,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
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
    return JournalActivityDays.build(
      recordedDays: recorded,
      completedAt: completedAt,
      now: now,
      calendar: calendar
    )
  }

  @MainActor
  private func loadCalendarEvents() async {
    guard includeCalendar, CalendarService.access == .granted else {
      calendarEvents = []
      return
    }
    let loaded = await CalendarService.events(
      on: selectedDate,
      calendarIdentifiers: JournalDigest.calendarIdentifiers(selectedCalendarIDs)
    )
    guard !Task.isCancelled else { return }
    calendarEvents = loaded
  }

  @ViewBuilder
  private func dayContent(digest: JournalDigest, now: Date) -> some View {
    let plan = JournalDayLinePlan.stacked(
      items: digest.items,
      day: selectedDate,
      now: now,
      targetLength: max(timelineHeight, 60),
      calendar: calendar
    )
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if !digest.allDayEvents.isEmpty {
        allDayRow(digest.allDayEvents)
      }
      if digest.items.isEmpty {
        MemoraEmptyNote("この日の記録はまだありません。")
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.xl)
      } else if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          ForEach(digest.items) { item in
            timelineRow(item, now: now)
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
      } else {
        ZStack(alignment: .topLeading) {
          VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
            ForEach(digest.items) { item in
              timelineRow(item, now: now)
            }
          }
          .padding(.horizontal, MemoraSpacing.screen)
          .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
          } action: { height in
            guard height > 0, abs(height - timelineHeight) > 0.5 else { return }
            timelineHeight = height
          }

          JournalLineScrubber(
            segments: plan.segments,
            axis: .vertical,
            lineWidth: 2.5,
            spots: plan.spots,
            showsLabel: true
          )
          .offset(x: MemoraSpacing.screen + timeColumnWidth)
          .allowsHitTesting(!plan.spots.isEmpty)
          .accessibilityHidden(plan.spots.isEmpty)
        }
      }
    }
    .padding(.top, MemoraSpacing.section + MemoraSpacing.xs)
  }

  private func allDayRow(_ events: [JournalCalendarEvent]) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text("終日")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(events.map(\.title).joined(separator: " · "))
        .font(MemoraTypography.metadata.weight(.medium))
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, MemoraSpacing.screen)
  }

  @ViewBuilder
  private func timelineRow(_ item: JournalTimelineItem, now: Date) -> some View {
    if case .nowMarker = item {
      nowMarkerRow
    } else if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(rowTime(item))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        rowContent(item, now: now)
      }
    } else {
      HStack(alignment: .top, spacing: 0) {
        timeLabel(rowTime(item))
        Color.clear.frame(width: lineColumnWidth, height: 1)
        rowContent(item, now: now)
          .padding(.leading, contentGap)
      }
    }
  }

  private func rowTime(_ item: JournalTimelineItem) -> String {
    switch item {
    case .record(let meeting): JournalDayLinePlan.clock(meeting.createdAt)
    case .calendarEvent(let event): JournalDayLinePlan.clock(event.start)
    case .entry(let entry): JournalDayLinePlan.clock(entry.occurredAt)
    case .movement(let movement): JournalDayLinePlan.clock(movement.start)
    case .completedTask(let task): task.completedAt.map(JournalDayLinePlan.clock) ?? ""
    case .nowMarker: "いま"
    }
  }

  @ViewBuilder
  private func rowContent(_ item: JournalTimelineItem, now: Date) -> some View {
    switch item {
    case .record(let meeting):
      meetingCard(meeting, entry: nil, event: nil, item: item)
    case .calendarEvent(let event):
      if let meetingID = event.meetingID, let meeting = model.meeting(id: meetingID) {
        meetingCard(meeting, entry: nil, event: event, item: item)
      } else {
        eventRow(event, now: now, item: item)
      }
    case .entry(let entry):
      entryRow(entry, item: item)
    case .movement(let movement):
      movementRow(movement)
    case .completedTask(let task):
      completedTaskRow(task)
    case .nowMarker:
      EmptyView()
    }
  }

  @ViewBuilder
  private var nowMarkerRow: some View {
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        HStack(spacing: MemoraSpacing.sm) {
          Text("いま")
            .font(MemoraTypography.metadata.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
          Circle()
            .fill(MemoraPalette.textPrimary)
            .frame(width: 12, height: 12)
            .accessibilityHidden(true)
        }
        Text("Omiの録音は準備中")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel("いま、Omiの録音は準備中")
    } else {
      HStack(alignment: .center, spacing: 0) {
        Text("いま")
          .font(MemoraTypography.metadata.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: timeColumnWidth, alignment: .leading)
        Circle()
          .fill(MemoraPalette.textPrimary)
          .frame(width: 12, height: 12)
          .overlay {
            Circle().stroke(MemoraPalette.background, lineWidth: 2)
          }
          .frame(width: lineColumnWidth)
          .accessibilityHidden(true)
        Text("Omiの録音は準備中")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.leading, contentGap)
          .accessibilityLabel("いま、Omiの録音は準備中")
        Spacer(minLength: 0)
      }
    }
  }

  private func timeLabel(_ text: String) -> some View {
    Text(text)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .lineLimit(1)
      .fixedSize(horizontal: true, vertical: false)
      .frame(width: timeColumnWidth, alignment: .leading)
  }

  private func meetingCard(_ meeting: Meeting, entry: LifeLogEntry?, event: JournalCalendarEvent?, item: JournalTimelineItem) -> some View {
    let folder = meeting.spaceID.flatMap { model.space(id: $0)?.name }
    let metaParts = [MemoraFormat.durationLabel(meeting.duration), folder].compactMap { $0 }
    let summarySource: String
    if let point = meeting.keyPoints.first, !point.isEmpty {
      summarySource = point
    } else if let decision = meeting.decisions.first, !decision.isEmpty {
      summarySource = decision
    } else if !meeting.shortSummaryPreview.isEmpty {
      summarySource = meeting.shortSummaryPreview
    } else if let entry, !entry.summary.isEmpty {
      summarySource = entry.summary
    } else {
      summarySource = meeting.notes
    }
    let summary = JournalRecapWriter.excerpt(summarySource, limit: 90)
    let photos = includePhotos ? (meeting.photoFileNames ?? []) : []
    let face = JournalDigest.faces(for: [item], model: model, limit: 1).first

    return Button {
      InteractionFeedback.shared.send(.tap)
      selectedItem = item
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Text(meeting.displayTitle)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          if let face {
            PersonAvatar(name: face.name, size: 26, photoData: face.photoData)
          }
        }
        if !metaParts.isEmpty {
          Text(metaParts.joined(separator: " · "))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        if !summary.isEmpty {
          Text(summary)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.leading)
            .padding(.top, MemoraSpacing.xxs)
        }
        if !photos.isEmpty {
          HStack(spacing: MemoraSpacing.sm) {
            ForEach(Array(photos.prefix(3).enumerated()), id: \.offset) { _, name in
              JournalPhotoThumb(name: name, size: CGSize(width: 68, height: 52))
            }
          }
          .padding(.top, MemoraSpacing.sm)
        }
      }
      .padding(.horizontal, MemoraSpacing.md + MemoraSpacing.xxs)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 97, alignment: .topLeading)
      .background(
        MemoraPalette.card,
        in: RoundedRectangle(cornerRadius: JournalRadius.dayCard, style: .continuous)
      )
      .contentShape(RoundedRectangle(cornerRadius: JournalRadius.dayCard, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(cardAccessibility(title: meeting.displayTitle, meta: metaParts.joined(separator: "、"), summary: summary))
    .accessibilityHint("記録の詳細を開きます")
  }

  private func eventRow(_ event: JournalCalendarEvent, now: Date, item: JournalTimelineItem) -> some View {
    let isFuture = event.start > now
    let duration = event.end.timeIntervalSince(event.start)
    let detail: String? = isFuture
      ? "これから · \(MemoraFormat.durationLabel(duration))"
      : (event.location?.isEmpty == false ? event.location : nil)
    return Button {
      InteractionFeedback.shared.send(.tap)
      selectedCalendarEvent = event
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Text(event.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(isFuture ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          if !isFuture {
            MemoraDrawnTemplateThumb(choice: nil, width: 27)
          }
        }
        if let detail {
          Label(detail, icon: isFuture ? .calendar : .mappin)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .labelStyle(.titleAndIcon)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private func entryRow(_ entry: LifeLogEntry, item: JournalTimelineItem) -> some View {
    if entry.meetingID != nil, let meetingID = entry.meetingID, let meeting = model.meeting(id: meetingID) {
      meetingCard(meeting, entry: entry, event: nil, item: item)
    } else if entry.kind == .memo && entry.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      Button {
        InteractionFeedback.shared.send(.tap)
        selectedEntry = entry
      } label: {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(entry.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Label("自分のひとこと", icon: .pencil)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityElement(children: .combine)
      .accessibilityHint("記録を開きます")
    } else if entry.kind == .event {
      Button {
        InteractionFeedback.shared.send(.tap)
        selectedEntry = entry
      } label: {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(entry.title)
              .font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.leading)
              .fixedSize(horizontal: false, vertical: true)
            if let location = entry.locationName, !location.isEmpty {
              Label(location, icon: .mappin)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            let excerpt = JournalRecapWriter.excerpt(entry.summary, limit: 90)
            if !excerpt.isEmpty {
              Text(excerpt)
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .multilineTextAlignment(.leading)
            }
          }
          Spacer(minLength: 0)
          MemoraDrawnTemplateThumb(choice: nil, width: 27)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityElement(children: .combine)
      .accessibilityHint("記録を開きます")
    } else {
      entryCard(entry, item: item)
    }
  }

  private func entryCard(_ entry: LifeLogEntry, item: JournalTimelineItem) -> some View {
    let excerpt = JournalRecapWriter.excerpt(entry.summary, limit: 90)
    let face = JournalDigest.faces(for: [item], model: model, limit: 1).first
    return Button {
      InteractionFeedback.shared.send(.tap)
      selectedEntry = entry
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Text(entry.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          if let face {
            PersonAvatar(name: face.name, size: 26, photoData: face.photoData)
          }
        }
        Text(entry.kind.label)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        if !excerpt.isEmpty {
          Text(excerpt)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.top, MemoraSpacing.xxs)
        }
        if includePhotos, let name = entry.photoFileName {
          JournalPhotoThumb(name: name, size: CGSize(width: 68, height: 52))
            .padding(.top, MemoraSpacing.sm)
        }
      }
      .padding(.horizontal, MemoraSpacing.md + MemoraSpacing.xxs)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .topLeading)
      .background(
        MemoraPalette.card,
        in: RoundedRectangle(cornerRadius: JournalRadius.dayCard, style: .continuous)
      )
      .contentShape(RoundedRectangle(cornerRadius: JournalRadius.dayCard, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("記録を開きます")
  }

  private func movementRow(_ movement: JournalMovement) -> some View {
    let stations = movement.entries.map { JournalMovementSheet.stationName(from: $0.title) }
    let uniqueStations = stations.reduce(into: [String]()) { result, name in
      if !result.contains(name) { result.append(name) }
    }
    let duration = movement.end.timeIntervalSince(movement.start)
    let distance = movementDistance(movement)
    let parts = [duration > 0 ? MemoraFormat.durationLabel(duration) : nil, distance].compactMap { $0 }
    return Button {
      InteractionFeedback.shared.send(.tap)
      selectedMovement = movement
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(uniqueStations.isEmpty ? "移動" : uniqueStations.joined(separator: " → "))
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        if !parts.isEmpty {
          Label(parts.joined(separator: " · "), icon: .mappin)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("移動の記録を開きます")
  }

  private func movementDistance(_ movement: JournalMovement) -> String? {
    let points = movement.entries.compactMap { entry -> CLLocation? in
      guard let latitude = entry.latitude, let longitude = entry.longitude else { return nil }
      return CLLocation(latitude: latitude, longitude: longitude)
    }
    guard points.count > 1 else { return nil }
    var meters: CLLocationDistance = 0
    for index in 1..<points.count {
      meters += points[index - 1].distance(from: points[index])
    }
    guard meters > 0 else { return nil }
    if meters >= 1_000 {
      return String(format: "%.1fkm", meters / 1_000)
    }
    return "\(Int(meters.rounded()))m"
  }

  private func completedTaskRow(_ task: MemoraTask) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.journalPath.append(.tasks)
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(task.title)
          .font(MemoraTypography.rowTitle)
          .memoraStruck(true)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Text("完了")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("タスクを開きます")
  }

  private func cardAccessibility(title: String, meta: String, summary: String) -> String {
    [title, meta, summary].filter { !$0.isEmpty }.joined(separator: "、")
  }
}

/// A small attached photo on a day card. The tile keeps its quiet surface
/// until the thumbnail is decoded, then shows the photo.
private struct JournalPhotoThumb: View {
  var name: String
  var size: CGSize
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
      } else {
        Image(icon: .photo, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(width: size.width, height: size.height)
    .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
    .task(id: name) {
      image = await MediaImageCache.image(named: name, maxPixelSize: 300)
    }
    .accessibilityHidden(true)
  }
}
