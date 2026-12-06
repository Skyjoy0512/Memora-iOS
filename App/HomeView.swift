import EventKit
import SwiftUI

/// The landing screen. It answers "what happened today" first, then lets the
/// day unroll as a timeline of everything Memora captured.
struct HomeView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var query = ""
  @State private var isSearching = false
  /// The journal entry opened from the timeline.
  @State private var openEntry: LifeLogEntry?
  /// The day the Journal is showing.
  @State private var selectedDate = Calendar.current.startOfDay(for: .now)
  @State private var timelineScrollPosition = ScrollPosition()
  /// Calendar events for the selected day, read from EventKit when that is on.
  @State private var calendarLoad = MemoraLoadSnapshot<JournalCalendarRequest, [JournalCalendarEvent]>()
  @State private var calendarRefresh = 0
  /// The journey whose station list is open.
  @State private var openMovement: JournalMovement?
  /// The calendar event whose detail sheet is open.
  @State private var openCalendarEvent: JournalCalendarEvent?
  @State private var showsReview = false
  @State private var showsSummary = false
  @State private var editingTask: MemoraTask?
  @State private var backdrops = JournalBackdropSelection()
  @State private var journalCreation: JournalCreationRequest?
  @Namespace private var summaryNamespace
  @AppStorage("memora.journal.showCalendarEvents") private var showCalendarEvents = false
  @AppStorage("memora.journal.calendarIDs") private var journalCalendarIDsValue = ""
  @AppStorage("memora.journal.healthReviewEnabled") private var healthEnabled = false
  @State private var healthLoader = HealthReviewService.makeLoader()
  @State private var healthRefreshID = 0

  private var journalCalendarIDs: [String] {
    journalCalendarIDsValue.isEmpty ? [] : journalCalendarIDsValue.components(separatedBy: "\n")
  }
  private var calendarRequest: JournalCalendarRequest {
    .init(date: selectedDate, calendarIDs: journalCalendarIDs, enabled: showCalendarEvents, refresh: calendarRefresh)
  }

  private var calendarEvents: [JournalCalendarEvent] {
    showCalendarEvents ? calendarLoad.value(for: calendarRequest.contentKey) ?? [] : []
  }

  /// The day "today" meant when the screen was last seen, so a journal left
  /// open past midnight follows the new day.
  @State private var todayAnchor = Calendar.current.startOfDay(for: .now)
  @Binding var quickAction: RootTabQuickAction?
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model
    let entries = matchingEntries
    let healthRequest = JournalHealthRequest(period: .day(selectedDate), enabled: healthEnabled,
      teamID: model.currentTeamID, isActive: scenePhase == .active, isReviewPresented: showsReview,
      refreshID: healthRefreshID)
    let visibleHealth = healthRequest.canRead && healthLoader.period == healthRequest.period ? healthLoader.snapshot : nil

    NavigationStack(path: $model.homePath) {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
          // Searching replaces the journal with its results, so the calendar
          // and the day's timeline step aside instead of sitting under them.
          if isSearching {
            searchResults(entries)
          } else {
            // Search only renders matches; do not scan every task and record
            // for a recap that is not on screen on each input update.
            let ownTasks = model.ownTasks
            let markedDays = JournalActivityDays.build(
              recordedDays: model.markedLifeLogDays.union(model.markedMeetingDays),
              completedAt: ownTasks.filter { $0.isCompleted }.compactMap(\.completedAt))
            let recap = JournalDailyRecap.build(date: selectedDate, meetings: model.meetings,
              tasks: ownTasks, entries: model.lifeLogEntries, spaces: model.spaces,
              people: model.people, events: calendarEvents, health: visibleHealth)
            let dateLayout = typeSize.isAccessibilitySize
              ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
              : AnyLayout(HStackLayout(spacing: MemoraSpacing.md))
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              if model.isRecording { ActiveRecordingStrip() }
              if model.hasSampleContent { SampleNoticeRow() }
              dateLayout {
                Text(MemoraFormat.monthTitle(selectedDate))
                  .font(MemoraTypography.editorialTitle)
                  .fixedSize(horizontal: false, vertical: true)
                  .accessibilityAddTraits(.isHeader)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                if !isViewingToday {
                  Button {
                    InteractionFeedback.shared.send(.selection)
                    goToToday()
                  } label: {
                    Text("今日")
                      .font(MemoraTypography.secondary.weight(.medium))
                      .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
                      .contentShape(Rectangle())
                  }
                  .accessibilityLabel("今日に戻る")
                }
              }
              .frame(minHeight: MemoraSpacing.touchTarget)
              JournalCalendar(selectedDate: $selectedDate, markedDays: markedDays)
            }

            if showCalendarEvents {
              MemoraLoadingContainer(state: calendarLoad.state(for: calendarRequest.contentKey), label: "この日の予定を確認しています…", activityID: calendarLoad.activityID) {
                EmptyView()
              }
            }

            if entries.isEmpty, calendarEvents.isEmpty, !recap.hasActivity {
              emptyDay
            } else {
              timelineContent(entries, tasks: ownTasks)
            }
            if recap.hasActivity {
              Button("1日のサマリー", icon: .chevronRight) {
                InteractionFeedback.shared.send(.tap)
                showsSummary = true
              }
              .font(MemoraTypography.secondary)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .matchedTransitionSource(id: "journalSummary", in: summaryNamespace)
            }
            if let review = model.unreadWeeklyReview {
              NavigationLink(value: LibraryRoute.document(review.id)) {
                Label("先週の振り返り", icon: .chevronRight)
                  .font(MemoraTypography.secondary)
                  .frame(minHeight: MemoraSpacing.touchTarget)
              }
            }
            if healthRequest.canRead, selectedDate <= .now {
              DisclosureGroup("健康と活動") {
                HealthReviewStatusView(loader: healthLoader, period: healthRequest.period) { healthRefreshID += 1 }
              }
              .font(MemoraTypography.secondary)
              .frame(minHeight: MemoraSpacing.touchTarget)
            }
            if !recap.hasActivity, !recap.isFuture {
              Button("振り返りを見る") {
                InteractionFeedback.shared.send(.tap)
                showsReview = true
              }
                .font(.subheadline)
                .frame(minHeight: 44)
            }
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .frame(maxWidth: .infinity)
        // The measured footer lets the last entry scroll clear of its controls.
        .padding(.bottom, model.bottomContentClearance)
      }
      .scrollPosition($timelineScrollPosition)
      .refreshable {
        await model.refresh()
        if healthRequest.canRead { await healthLoader.load(healthRequest.period) }
      }
      .memoraAppear()
      .background(MemoraPalette.background)
      .navigationTitle("")
      .navigationBarTitleDisplayMode(.inline)
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ジャーナルを検索")
      .toolbar {
        ToolbarActionItem(placement: .topBarLeading) {
          ToolbarIconButton("メニュー", icon: .line3Horizontal) {
            onOpenSidebar()
          }
        }

        ToolbarItem(placement: .topBarTrailing) {
          RecorderStatusToolbarButton(compactWhenDisconnected: true)
        }

      }
      .onChange(of: model.sidebarSearchRequest) { _, request in
        guard request != nil, model.selectedTab == .home, !model.isToolsPresented,
              model.homePath.isEmpty else { return }
        isSearching = true
      }
      .sheet(isPresented: $showsReview) {
        JournalReviewView(date: selectedDate)
      }
      .sheet(item: $editingTask) { task in TaskEditView(task: task) }
      .fullScreenCover(isPresented: $showsSummary) {
        if reduceMotion {
          JournalSummaryView(date: selectedDate, backdrops: $backdrops, events: calendarEvents, health: visibleHealth)
        } else {
          JournalSummaryView(date: selectedDate, backdrops: $backdrops, events: calendarEvents, health: visibleHealth)
            .navigationTransition(.zoom(sourceID: "journalSummary", in: summaryNamespace))
        }
      }
      .sheet(item: $openEntry) { entry in
        LifeLogEntryDetailView(entryID: entry.id)
      }
      .sheet(item: $openMovement) { movement in
        JournalMovementSheet(movement: movement)
      }
      .sheet(item: $openCalendarEvent, onDismiss: { calendarRefresh += 1 }) { event in
        CalendarEventSheet(event: event)
      }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        refreshTodayIfNeeded()
        calendarRefresh += 1
      }
      .task(id: calendarRequest) { await loadEvents(calendarRequest) }
      .task(id: healthRequest) {
        guard healthRequest.canRead else { healthLoader.clear(); return }
        await healthLoader.load(healthRequest.period, requestsAccess: healthRequest.refreshID > 0)
      }
      .onDisappear { if !showsSummary { healthLoader.clear() } }
      .onChange(of: selectedDate) { _, date in backdrops.select(date) }
      .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
        calendarRefresh += 1
      }
      .navigationDestination(for: LibraryRoute.self) { route in
        LibraryDestinationView(route: route)
      }
    }
    .sheet(item: $journalCreation) { request in
      LifeLogCreationSheet(date: request.date, eventDate: request.date, initialKind: request.kind)
    }
    .onChange(of: quickAction, initial: true) { _, action in
      guard let action else { return }
      quickAction = nil
      guard model.selectedTab == .home, journalCreation == nil else { return }
      switch action {
      case .journalEvent: beginJournalEntry(kind: .event)
      case .journalWrite: beginJournalEntry()
      case .journalToday:
        model.homePath = []
        goToToday()
      default: break
      }
    }
  }

  private func goToToday() {
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      selectedDate = Calendar.current.startOfDay(for: .now)
      timelineScrollPosition.scrollTo(edge: .top)
    }
  }

  /// UI additions follow the day being read; external new-memo actions keep now.
  private func beginJournalEntry(kind: LifeLogKind = .memo) {
    let date = JournalInsertionTime.suggestion(on: selectedDate)
    journalCreation = JournalCreationRequest(date: date, kind: kind)
  }

  private func beginJournalEntry(after index: Int, in items: [JournalTimelineItem],
                                 kind: LifeLogKind = .memo) {
    let now = Date.now
    let dates = items.map { item -> Date? in
      if case .nowMarker = item { return nil }
      return item.date(on: selectedDate, now: now)
    }
    let date = JournalInsertionTime.suggestion(on: selectedDate, after: index, dates: dates, now: now)
    journalCreation = JournalCreationRequest(date: date, kind: kind)
  }

  private func journalAddActions(after index: Int, in items: [JournalTimelineItem]) -> [JournalAddAction] {
    let add: (LifeLogKind) -> JournalAddAction = { kind in
      JournalAddAction(title: kind.label + "を追加", icon: kind.symbol) {
        beginJournalEntry(after: index, in: items, kind: kind)
      }
    }
    return [
      add(.event),
      add(.memo),
      add(.photo),
      JournalAddAction(title: "録音を追加", icon: .waveform) {
        Task { await model.startCapture(spaceID: nil) }
      }
    ]
  }

  private struct JournalCreationRequest: Identifiable {
    var id = UUID()
    var date: Date
    var kind: LifeLogKind
  }

  /// The selected day has nothing on it yet.
  private var emptyDay: some View {
    MemoraEmptyState(icon: .waveformPathEcg,
      title: "\(selectedDayLabel)の記録はありません",
      message: LocalizedStringKey(emptyDescription), actionTitle: "記録を追加", actionIcon: .squareAndPencil) {
      InteractionFeedback.shared.send(.tap)
      beginJournalEntry()
    }
  }

  /// Every day's matches, newest day first. Before anything is typed it says
  /// what the search covers rather than showing the journal behind it.
  @ViewBuilder
  private func searchResults(_ entries: [LifeLogEntry]) -> some View {
    if !CollectionSearch.hasQuery(query) {
      CollectionSearchState(title: "ジャーナルを検索",
        message: "日付をまたいで、記録のタイトルや本文から探せます。", isEmbedded: true)
    } else if entries.isEmpty {
      CollectionSearchState(title: "見つかりませんでした",
        message: "別の語句を入力してください。",
        clear: { query = "" }, clearTitle: "検索をやり直す", isEmbedded: true)
    } else {
      ForEach(dayGroups(of: entries)) { group in
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(dayLabel(for: group.day))
            .font(.title2.bold())

          LazyVStack(spacing: 0) {
            ForEach(group.entries) { entry in
              entryView(entry)
            }
          }
        }
      }
    }
  }

  /// True while the journal is showing the current day.
  private var isViewingToday: Bool {
    Calendar.current.isDateInToday(selectedDate)
  }

  private var selectedDayLabel: String {
    if isViewingToday { return "今日" }
    return MemoraFormat.shortDate(selectedDate)
  }

  /// A journal left open past midnight should move to the new day, unless the
  /// person had picked another day themselves.
  private func refreshTodayIfNeeded() {
    let today = Calendar.current.startOfDay(for: .now)
    guard today != todayAnchor else { return }
    if selectedDate == todayAnchor {
      selectedDate = today
    }
    todayAnchor = today
  }

  private var matchingEntries: [LifeLogEntry] {
    // A search looks across every day; the journal otherwise shows the day
    // picked in the calendar, taken from the index built with the records.
    let base = !CollectionSearch.hasQuery(query) ? entriesForSelectedDay : model.newestLifeLogEntries

    guard CollectionSearch.hasQuery(query) else { return base }
    return base.filter {
      CollectionSearch.matches(query, fields: [$0.title, $0.summary, $0.source.label])
    }
  }

  /// The selected day's records, read from the model's day index.
  private var entriesForSelectedDay: [LifeLogEntry] {
    let calendar = Calendar.current
    return model.lifeLogDays.first { calendar.isDate($0.day, inSameDayAs: selectedDate) }?.entries ?? []
  }

  /// Reads the selected day's events when the journal is set to show them.
  private func loadEvents(_ request: JournalCalendarRequest) async {
    guard !Task.isCancelled else { return }
    let token = calendarLoad.begin(request.contentKey)
    guard request.enabled else {
      calendarLoad.finish([], isEmpty: true, token: token)
      return
    }
    let events = await CalendarService.events(on: request.date,
      calendarIdentifiers: request.calendarIDs.isEmpty ? nil : request.calendarIDs)
    guard !Task.isCancelled, calendarRequest == request else { calendarLoad.cancel(token); return }
    calendarLoad.finish(events, isEmpty: events.isEmpty, token: token)
  }

  private var emptyDescription: String {
    if isViewingToday {
      return "録音やメモを追加すると、1日の出来事を時間順に振り返れます。"
    }
    return "この日の出来事をメモできます。現在の記録は上部の「今日」から確認できます。"
  }

  /// The selected day's timeline: records, events and movements in morning to
  /// night order, with an "now" line when it is today.
  @ViewBuilder
  private func timelineContent(_ entries: [LifeLogEntry], tasks: [MemoraTask]) -> some View {
    let timeline = JournalTimelineBuilder.build(
      day: selectedDate,
      entries: entries,
      events: calendarEvents,
      meetings: model.meetings,
      tasks: tasks
    )

    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      // The day heading the list had before, with the rows grouped under it and
      // the all-day events right below it.
      Text("タイムライン")
        .font(MemoraTypography.body.weight(.semibold))
        .accessibilityAddTraits(.isHeader)

      if !timeline.allDayEvents.isEmpty {
        allDayEventChips(timeline.allDayEvents)
      }

      LazyVStack(spacing: 0) {
        ForEach(Array(timeline.items.enumerated()), id: \.element.id) { index, item in
          let nextDate = index + 1 < timeline.items.count
            ? timeline.items[index + 1].date(on: selectedDate) : nil
          VStack(alignment: .leading, spacing: 0) {
            timelineRow(item, connectsToNext: index < timeline.items.count - 1, nextDate: nextDate)
          }
          .contextMenu {
            Section("この後に追加") {
              ForEach(journalAddActions(after: index, in: timeline.items)) { action in
                Button(action.title, icon: action.icon, action: action.handler)
              }
            }
          }
          .accessibilityAction(named: "この後に記録を追加") {
            beginJournalEntry(after: index, in: timeline.items)
          }
        }
        JournalTimelineAddRow(label: "記録を追加", isLast: true,
          menuActions: journalAddActions(after: timeline.items.count - 1, in: timeline.items))
      }
    }
  }

  @ViewBuilder
  private func timelineRow(_ item: JournalTimelineItem, connectsToNext: Bool, nextDate: Date?) -> some View {
    switch item {
    case .entry(let entry):
      entryView(entry, connectsToNext: connectsToNext, nextDate: nextDate)
    case .record(let meeting):
      let time = meeting.createdAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ja_JP")))
      NavigationLink(value: LibraryRoute.meeting(meeting.id)) {
        JournalTimelineRow(time: time,
          date: meeting.createdAt, icon: meeting.source.icon, connectsToNext: connectsToNext, nextDate: nextDate) {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text(time).font(MemoraTypography.metadata.monospacedDigit()).foregroundStyle(.secondary)
            Text(meeting.displayTitle).font(MemoraTypography.body.weight(.medium))
              .fixedSize(horizontal: false, vertical: true)
            Text(meeting.summaryPreview.isEmpty ? "記録の詳細を確認" : meeting.summaryPreview)
              .font(MemoraTypography.secondary)
              .foregroundStyle(.secondary)
              .lineSpacing(3)
              .lineLimit(3)
          }
        }
      }
      .buttonStyle(.plain)
      .accessibilityHint("記録の詳細を開きます")
    case .calendarEvent(let event):
      JournalCalendarEventRow(day: selectedDate, event: event, onOpen: { openCalendarEvent = $0 }, connectsToNext: connectsToNext, nextDate: nextDate)
    case .movement(let movement):
      JournalMovementRow(movement: movement, onOpen: { openMovement = $0 }, connectsToNext: connectsToNext, nextDate: nextDate)
    case .nowMarker:
      nowMarker
    case .completedTask(let task):
      let time = task.completedAt?.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ja_JP"))) ?? ""
      Button {
        InteractionFeedback.shared.send(.tap)
        editingTask = task
      } label: {
        JournalTimelineRow(time: time,
          date: task.completedAt ?? selectedDate, icon: .checkmark, connectsToNext: connectsToNext, nextDate: nextDate) {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text(time).font(MemoraTypography.metadata.monospacedDigit()).foregroundStyle(.secondary)
            Text(task.title).font(MemoraTypography.body.weight(.medium))
              .fixedSize(horizontal: false, vertical: true)
            Text("タスクを完了").font(MemoraTypography.secondary).foregroundStyle(.secondary)
          }
        }
      }
      .buttonStyle(.plain)
      .accessibilityHint("タスクの詳細を開きます")
    }
  }

  @ViewBuilder
  private func entryView(_ entry: LifeLogEntry, connectsToNext: Bool = false, nextDate: Date? = nil) -> some View {
    if let meetingID = entry.meetingID {
      NavigationLink(value: LibraryRoute.meeting(meetingID)) {
        LifeLogRow(entry: entry, connectsToNext: connectsToNext, nextDate: nextDate)
      }
      .buttonStyle(.plain)
    } else {
      LifeLogRow(entry: entry, connectsToNext: connectsToNext, nextDate: nextDate)
        .contentShape(Rectangle())
        .onTapGesture {
          InteractionFeedback.shared.send(.tap)
          openEntry = entry
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("記録を開きます")
        .accessibilityAction(named: "開く") {
          InteractionFeedback.shared.send(.tap)
          openEntry = entry
        }
    }
  }

  /// The "now" line, in the primary colour (red stays for recording only).
  private var nowMarker: some View {
    HStack(spacing: 8) {
      Text("いま")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.primary)
      Rectangle()
        .fill(Color.primary.opacity(0.25))
        .frame(height: 1)
    }
    .padding(.vertical, MemoraSpacing.sm)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("いま")
  }

  private func allDayEventChips(_ events: [JournalCalendarEvent]) -> some View {
    ScrollView(.horizontal) {
      HStack(spacing: 8) {
        ForEach(events) { event in
          if let meetingID = event.meetingID {
            NavigationLink(value: LibraryRoute.meeting(meetingID)) {
              allDayChip(event)
            }
            .buttonStyle(.plain)
          } else {
            Button {
              openCalendarEvent = event
            } label: {
              allDayChip(event)
            }
            .buttonStyle(.plain)
            .accessibilityHint("予定の詳細を開きます")
          }
        }
      }
    }
    .scrollIndicators(.hidden)
  }

  private func allDayChip(_ event: JournalCalendarEvent) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      if let color = event.calendarColor {
        Circle()
          .fill(color)
          .frame(width: 8, height: 8)
      }
      Text(event.title)
        .font(.caption.weight(.medium))
        .foregroundStyle(.primary)
    }
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.vertical, MemoraSpacing.sm)
    .background(Color.primary.opacity(0.06), in: Capsule())
    .contentShape(Capsule())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("終日の予定、\(event.title)、\(event.calendarTitle)")
  }

  private func dayGroups(of entries: [LifeLogEntry]) -> [LifeLogDayGroup] {
    let grouped = Dictionary(grouping: entries) {
      Calendar.current.startOfDay(for: $0.createdAt)
    }
    return grouped
      .map { LifeLogDayGroup(day: $0.key, entries: $0.value.sorted { $0.createdAt > $1.createdAt }) }
      .sorted { $0.day > $1.day }
  }

  private func dayLabel(for day: Date) -> String {
    if Calendar.current.isDateInToday(day) { return "今日" }
    if Calendar.current.isDateInYesterday(day) { return "昨日" }
    return MemoraFormat.shortDate(day)
  }
}
