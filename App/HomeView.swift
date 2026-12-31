import EventKit
import SwiftUI

/// Home is the meeting surface: what is coming up, and the minutes that were
/// left behind. It never becomes a dashboard; every section is a real list or
/// is left out when it is empty.
struct HomeView: View {
  @Environment(MemoraModel.self) var model
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @Environment(\.scenePhase) var scenePhase
  @Environment(\.dynamicTypeSize) var typeSize
  @Environment(\.openURL) var openURL
  @State var upcoming = UpcomingMeetingStore()
  @State var renameTarget: Meeting?
  @State var moveTarget: Meeting?
  @State var shareTarget: Meeting?
  @State var query = ""
  @State var isSearching = false
  @State var homeSearchMatches: [UUID] = []
  @State var completedHomeSearch: HomeSearchRequest?
  /// How much of the older history Home shows before the person asks for more.
  /// The whole archive stays one tap away under すべてのノート.
  @State var visiblePastCount = HomeMinutes.pageSize
  @State var calendarAccess = CalendarService.access
  @State var isCalendarConnectionPresented = false
  @State var calendarSheetHeight: CGFloat = 594
  @State var reminderNow = Date.now
  @State var sampleUnavailable = false
  @AppStorage(BackupPreferences.lastExportedAtKey) var lastExportedAt = 0.0
  @AppStorage(BackupPreferences.reminderDismissedUntilKey) var reminderDismissedUntil = 0.0
  @AppStorage("memora.home.hasEverHadRecord") var hasEverHadRecord = false
  @AppStorage("memora.home.calendarConnectDismissed") var calendarConnectDismissed = false
  @State var noticeDismissedThisLaunch = false
  @State var homeListHeight: CGFloat = 0
  @AppStorage(JournalPreferences.recapTimeMinutesKey) var recapTimeMinutes = JournalPreferences.defaultRecapTimeMinutes
  @AppStorage(JournalPreferences.hiddenIDsKey) var journalHiddenIDsValue = ""
  @AppStorage(JournalPreferences.includeRecordingsKey) var journalIncludeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) var journalIncludeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) var journalIncludePhotos = true
  @State var showsCalendarDismissedNotice = false
  @State var calendarDismissNoticeTask: Task<Void, Never>?
  @State var pullProgress: CGFloat = 0
  @State var isRefreshingHome = false
  @State var homePullPulse = false
  @State var homeScrollWasDriven = false
  @State var newlyArrivedMeetingID: UUID?
  @State var noticeNow = Date.now
  @State var arrivalHighlight = false
  @State var arrivalTask: Task<Void, Never>?
  @State var isNoteSelectionMode = false
  @State var selectedMeetingIDs: Set<UUID> = []
  @State var isNoteMovePresented = false
  @State var noteSharePayload: NoteSharePayload?
  @State var isNoteDeleteConfirmationPresented = false
  @Namespace var zoomNamespace
  var onOpenSidebar: () -> Void

  fileprivate enum HomeScrollAnchor {
    static let top = "home.top"
  }

  var isFirstRun: Bool {
    !hasEverHadRecord && model.isEmpty
  }

  var body: some View {
    @Bindable var model = model
    let request = model.homeSearchRequest(for: query)
    let groups = HomeMinutes.groups(filteredMeetings(for: request),
                                    pastLimit: isSearching ? nil : visiblePastCount)
    let defersCalendarRow = typeSize.isAccessibilitySize && !isSearching
      && calendarAccess != .granted && !calendarConnectDismissed
    let calendarGranted = calendarAccess == .granted
    let hasTodayEvent = upcoming.meetings.contains { Calendar.current.isDateInToday($0.start) }
    let night = nightRecap(now: noticeNow)
    let backupReminderDue = !isFirstRun && BackupPreferences.shouldShowHomeReminder(
      lastBackup: lastExportedAt > 0 ? Date(timeIntervalSince1970: lastExportedAt) : nil,
      dismissedUntil: reminderDismissedUntil > 0 ? Date(timeIntervalSince1970: reminderDismissedUntil) : nil,
      now: reminderNow,
      hasRecords: !model.isEmpty
    )
    let notice = HomeNoticePolicy.select(
      isFirstRun: isFirstRun,
      isSearching: isSearching,
      isRestoring: model.isRestoring,
      calendarGranted: calendarGranted,
      calendarConnectDismissed: calendarConnectDismissed,
      hasTodayEvent: hasTodayEvent,
      hasNightRecap: night != nil,
      backupReminderDue: backupReminderDue,
      noticeDismissedThisLaunch: noticeDismissedThisLaunch,
      recordCount: model.meetings.count
    )
    let showsTopNotice = notice != nil && !(notice == .calendarConnect && defersCalendarRow)
    let showsDeferredCalendarNotice = defersCalendarRow && notice == .calendarConnect
    let hasActiveRecordingRow = !isSearching && model.isRecording && !model.isCapturePresented

    return NavigationStack(path: $model.homePath) {
      ScrollViewReader { proxy in
      List {
        if isSearching && !CollectionSearch.hasQuery(query) {
          CollectionSearchState(
            title: "ノートを検索",
            message: "タイトル、文字起こし、決定事項、タスクから探せます。",
            isEmbedded: true
          )
          .homeTopAnchor()
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
        } else if isSearching && completedHomeSearch != request {
          MemoraSkeleton(rowCount: 2)
            .accessibilityRepresentation { Text("検索中") }
            .homeTopAnchor()
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        } else if isSearching && groups.recent.isEmpty && groups.past.isEmpty {
          CollectionSearchState(
            title: "見つかりませんでした",
            message: "別の語句を入力してください。",
            clear: { query = "" },
            clearTitle: "検索をやり直す",
            isEmbedded: true
          )
          .homeTopAnchor()
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
        } else if model.isRestoring {
          homeLoadingContent
        } else {
          if !isSearching {
            if hasActiveRecordingRow {
              ActiveRecordingStrip()
                .homeTopAnchor()
                .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                          bottom: MemoraSpacing.md, trailing: MemoraSpacing.screen))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            if showsTopNotice, let notice {
              homeNoticeRow(notice, night: night, anchorsTop: !hasActiveRecordingRow)
            }
          }
          if isSearching {
            minutesContent(groups, anchorsTop: true)
          } else if isFirstRun {
            firstRunContent(anchorsTop: !hasActiveRecordingRow && !showsTopNotice)
          } else {
            minutesContent(groups, anchorsTop: !hasActiveRecordingRow && !showsTopNotice)
            if showsDeferredCalendarNotice { upcomingCalendarRow }
          }
          if !isSearching && model.hasSampleContent {
            SampleNoticeRow()
              .listRowInsets(EdgeInsets(top: MemoraSpacing.md, leading: MemoraSpacing.screen,
                                        bottom: MemoraSpacing.md, trailing: MemoraSpacing.screen))
              .listRowSeparator(.hidden)
              .listRowBackground(Color.clear)
          }
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .contentMargins(.top, 0, for: .scrollContent)
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .tracksRootTabScroll()
      .memoraTabContent(isSelected: model.selectedTab == .home)
      .background(MemoraPalette.background)
      .memoraScreenEntrance()
      .overlay(alignment: .bottom) {
        if showsCalendarDismissedNotice {
          Text("あとから設定の「連携サービス」でつなげます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.lg)
            .padding(.vertical, MemoraSpacing.md)
            .memoraGlass(in: Capsule(), interactive: false, backed: false)
            .padding(.horizontal, MemoraSpacing.screen)
            .padding(.bottom, model.bottomControlsHeight + MemoraSpacing.sm)
            .transition(.opacity)
            .accessibilityAddTraits(.isStaticText)
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if isNoteSelectionMode {
          NoteSelectionBar(
            count: selectedMeetingIDs.count,
            onMove: { isNoteMovePresented = true },
            onShare: {
              if let payload = NoteSelectionActions.sharePayload(for: selectedMeetingIDs, in: model) {
                noteSharePayload = payload
              }
            },
            onAsk: { NoteSelectionActions.ask(about: selectedMeetingIDs, in: model); endNoteSelection() },
            onDelete: { isNoteDeleteConfirmationPresented = true }
          )
        }
      }
      .navigationTitle(isNoteSelectionMode ? "\(selectedMeetingIDs.count)件を選択" : "ホーム")
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
        homeListHeight = height
      }
      .memoraCenteredInlineTitle()
      .toolbar { homeToolbar }
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ノートを検索", selection: nil)
      .sheet(isPresented: $isNoteMovePresented) {
        BulkSpacePickerSheet(meetingIDs: selectedMeetingIDs) {
          endNoteSelection()
        }
      }
      .sheet(item: $noteSharePayload) { payload in
        ActivityView(items: payload.items) { _ in }
      }
      .alert("\(selectedMeetingIDs.count)件のノートを削除しますか？",
             isPresented: $isNoteDeleteConfirmationPresented) {
        Button("削除", role: .destructive) { deleteSelectedNotes() }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("選んだノートを「最近削除した項目」に移します。元に戻せます。")
      }
      .onChange(of: model.selectedTab) { _, tab in
        if tab != .home { endNoteSelection() }
      }
      .onChange(of: model.isFileSelectionActive) { _, active in
        if !active, isNoteSelectionMode { endNoteSelection() }
      }
      .navigationDestination(for: LibraryRoute.self) { route in
        destinationView(route)
      }
      .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.1),
                 value: model.meetingsNewestFirst.first?.id)
      .onScrollGeometryChange(for: CGFloat.self) { geometry in
        max(0, -(geometry.contentOffset.y + geometry.contentInsets.top))
      } action: { _, pull in
        guard !isRefreshingHome else { return }
        let next = min(1, max(0, pull / 62))
        if abs(next - pullProgress) > 0.01 { pullProgress = next }
      }
      .onScrollPhaseChange { _, phase in
        let driven = phase == .tracking || phase == .interacting
        if homeScrollWasDriven && !driven { finishHomePull() }
        homeScrollWasDriven = driven
      }
      .overlay(alignment: .top) {
        if pullProgress > 0 || isRefreshingHome {
          MemoraPullMark(progress: isRefreshingHome ? 1 : pullProgress, width: 44)
            .scaleEffect(y: homePullPulse && !reduceMotion ? 1.35 : 1, anchor: .center)
            .padding(.top, MemoraSpacing.xs)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
      .task {
        reminderNow = .now
        if !model.isEmpty { hasEverHadRecord = true }
        calendarAccess = CalendarService.access
        await upcoming.refresh()
        #if DEBUG
        if DebugUIPreview.isRequested("calendar") {
          isCalendarConnectionPresented = true
        }
        if DebugUIPreview.isRequested("calendar-cycle") {
          isCalendarConnectionPresented = true
          try? await Task.sleep(for: .seconds(3))
          isCalendarConnectionPresented = false
          try? await Task.sleep(for: .seconds(1))
          isCalendarConnectionPresented = true
          try? await Task.sleep(for: .seconds(2))
          isCalendarConnectionPresented = false
        }
        switch DebugUIPreview.requested {
        case "calendar-next", "calendar-ended", "calendar-free", "calendar-off":
          let calendar = Calendar.current
          func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)) ?? .now
          }
          func event(_ title: String, _ start: Date, _ minutes: Int, _ id: String) -> UpcomingMeeting {
            UpcomingMeeting(id: id, title: title, start: start,
                            end: start.addingTimeInterval(TimeInterval(minutes * 60)))
          }
          switch DebugUIPreview.requested {
          case "calendar-next":
            upcoming.setPreviewMeetings(
              [event("製品会議", at(2026, 12, 31, 10), 48, "preview-next")],
              now: at(2026, 12, 30, 9))
          case "calendar-ended":
            upcoming.setPreviewMeetings([
              event("製品会議", at(2026, 12, 30, 10), 45, "preview-ended-1"),
              event("採用の相談", at(2026, 12, 30, 13), 45, "preview-ended-2"),
              event("店舗の打ち合わせ", at(2026, 12, 30, 15), 45, "preview-ended-3"),
              event("製品会議", at(2027, 1, 4, 10), 48, "preview-ended-next")
            ], now: at(2026, 12, 30, 20))
          case "calendar-free":
            upcoming.setPreviewMeetings(
              [event("製品会議", at(2027, 1, 4, 10), 48, "preview-free")],
              now: at(2026, 12, 30, 14))
          default:
            upcoming.setPreviewMeetings(
              [event("製品会議", at(2027, 1, 4, 10), 48, "preview-off")],
              now: at(2027, 1, 2, 10))
          }
          calendarAccess = .granted
          try? await Task.sleep(for: .seconds(1))
          calendarAccess = .granted
        default:
          break
        }
        if DebugUIPreview.isRequested("calendar-event") {
          let today = Calendar.current.startOfDay(for: .now)
          let start = Calendar.current.date(byAdding: .hour, value: 13, to: today) ?? today
          let end = Calendar.current.date(byAdding: .hour, value: 14, to: today) ?? start
          let preview = [
            UpcomingMeeting(id: "preview", title: "memoraアプリ開発定例会", start: start, end: end)
          ]
          upcoming.setPreviewMeetings(preview)
          calendarAccess = .granted
          // A scene activation can refresh the real (denied) access after this
          // task starts; re-apply the screenshot fixture once the view is active.
          try? await Task.sleep(for: .seconds(1))
          upcoming.setPreviewMeetings(preview)
          calendarAccess = .granted
        }
        #endif
      }
      .task(id: request) {
        await runHomeSearch(request)
      }
      .task {
        while !Task.isCancelled {
          try? await Task.sleep(for: .seconds(30))
          guard !Task.isCancelled else { return }
          noticeNow = .now
        }
      }
      .onChange(of: upcoming.meetings, initial: true) { _, events in model.updateNextMeeting(from: events) }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        reminderNow = .now
        noticeNow = .now
        Task {
          calendarAccess = CalendarService.access
          await upcoming.refresh()
        }
      }
      .onChange(of: model.isEmpty) { _, empty in
        if !empty { hasEverHadRecord = true }
      }
      .onChange(of: lastExportedAt) { _, _ in reminderNow = .now }
      .onChange(of: reminderDismissedUntil) { _, _ in reminderNow = .now }
      .onDisappear {
        calendarDismissNoticeTask?.cancel()
        arrivalTask?.cancel()
      }
      .onChange(of: model.meetingsNewestFirst.first?.id) { old, new in
        guard model.selectedTab == .home, !isSearching, !model.isRestoring,
              let old, let new, old != new else { return }
        newlyArrivedMeetingID = new
        arrivalHighlight = true
        arrivalTask?.cancel()
        arrivalTask = Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(500))
          guard !Task.isCancelled else { return }
          withAnimation(reduceMotion ? nil : .easeOut(duration: 1.0)) {
            arrivalHighlight = false
          }
          try? await Task.sleep(for: .seconds(1))
          guard !Task.isCancelled else { return }
          if newlyArrivedMeetingID == new { newlyArrivedMeetingID = nil }
        }
      }
      .onChange(of: model.selectedTab) { _, tab in
        guard tab == .home else {
          isSearching = false
          newlyArrivedMeetingID = nil
          arrivalHighlight = false
          arrivalTask?.cancel()
          return
        }
        Task {
          calendarAccess = CalendarService.access
          await upcoming.refresh()
        }
      }
      .onChange(of: model.sidebarSearchRequest) { _, request in
        guard request != nil, model.selectedTab == .home, !model.isToolsPresented else { return }
        isSearching = true
      }
      .onChange(of: isSearching) { _, searching in
        guard model.selectedTab == .home else { return }
        model.isSearchActive = searching
      }
      .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
        Task { await upcoming.refresh() }
      }
      .sheet(item: $renameTarget) { meeting in
        RenameMeetingSheet(meeting: meeting)
      }
      .sheet(item: $moveTarget) { meeting in
        FolderPickerSheet(target: .meeting(meeting.id), initialMode: .move)
      }
      .sheet(item: $shareTarget) { meeting in
        NoteShareSheet(meeting: meeting)
      }
      .alert("サンプルを開けませんでした", isPresented: $sampleUnavailable) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("既存の記録は変更していません。個人ワークスペースと保存先の状態を確認してください。")
      }
      .onChange(of: model.tabReselectRequest) { _, request in
        guard request?.tab == .home else { return }
        if isSearching { isSearching = false }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
          proxy.scrollTo(HomeScrollAnchor.top, anchor: .top)
        }
      }
      }
    }
  }

}


struct HomeTopAnchorModifier: ViewModifier {
  var active: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    if active {
      content.id(HomeView.HomeScrollAnchor.top)
    } else {
      content
    }
  }
}

extension View {
  /// Marks the first real row as the scroll-to-top target without adding an
  /// empty List row above the content.
  func homeTopAnchor(_ active: Bool = true) -> some View {
    modifier(HomeTopAnchorModifier(active: active))
  }
}
