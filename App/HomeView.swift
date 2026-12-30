import EventKit
import SwiftUI

/// Home is the meeting surface: what is coming up, and the minutes that were
/// left behind. It never becomes a dashboard; every section is a real list or
/// is left out when it is empty.
struct HomeView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.openURL) private var openURL
  @State private var upcoming = UpcomingMeetingStore()
  @State private var renameTarget: Meeting?
  @State private var moveTarget: Meeting?
  @State private var shareTarget: Meeting?
  @State private var query = ""
  @State private var isSearching = false
  @State private var homeSearchMatches: [UUID] = []
  @State private var completedHomeSearch: HomeSearchRequest?
  /// How much of the older history Home shows before the person asks for more.
  /// The whole archive stays one tap away under すべてのノート.
  @State private var visiblePastCount = HomeMinutes.pageSize
  @State private var calendarAccess = CalendarService.access
  @State private var isCalendarConnectionPresented = false
  @State private var calendarSheetHeight: CGFloat = 594
  @State private var reminderNow = Date.now
  @State private var sampleUnavailable = false
  @AppStorage(BackupPreferences.lastExportedAtKey) private var lastExportedAt = 0.0
  @AppStorage(BackupPreferences.reminderDismissedUntilKey) private var reminderDismissedUntil = 0.0
  @AppStorage("memora.home.hasEverHadRecord") private var hasEverHadRecord = false
  @AppStorage("memora.home.calendarConnectDismissed") private var calendarConnectDismissed = false
  @State private var noticeDismissedThisLaunch = false
  @State private var homeListHeight: CGFloat = 0
  @AppStorage(JournalPreferences.recapTimeMinutesKey) private var recapTimeMinutes = JournalPreferences.defaultRecapTimeMinutes
  @AppStorage(JournalPreferences.hiddenIDsKey) private var journalHiddenIDsValue = ""
  @AppStorage(JournalPreferences.includeRecordingsKey) private var journalIncludeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var journalIncludeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var journalIncludePhotos = true
  @State private var showsCalendarDismissedNotice = false
  @State private var calendarDismissNoticeTask: Task<Void, Never>?
  @State private var pullProgress: CGFloat = 0
  @State private var isRefreshingHome = false
  @State private var homePullPulse = false
  @State private var homeScrollWasDriven = false
  @State private var newlyArrivedMeetingID: UUID?
  @State private var noticeNow = Date.now
  @State private var arrivalHighlight = false
  @State private var arrivalTask: Task<Void, Never>?
  @State private var isNoteSelectionMode = false
  @State private var selectedMeetingIDs: Set<UUID> = []
  @State private var isNoteMovePresented = false
  @State private var noteSharePayload: NoteSharePayload?
  @State private var isNoteDeleteConfirmationPresented = false
  @Namespace private var zoomNamespace
  var onOpenSidebar: () -> Void

  fileprivate enum HomeScrollAnchor {
    static let top = "home.top"
  }

  private var isFirstRun: Bool {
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
      .toolbarBackground(MemoraPalette.background, for: .navigationBar)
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
        ActivityView(items: [MeetingShareItem(meeting: meeting, text: MeetingShareText.make(meeting: meeting, tasks: model.tasks))]) { _ in }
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

  private var emptyHomeOptions: some View {
    sampleOption
      .frame(maxWidth: .infinity, alignment: .center)
  }

  private var sampleOption: some View {
    emptyHomeOption("要約済み音声のサンプルを見る", icon: .docText) {
      if !model.openSummarizedAudioSample() { sampleUnavailable = true }
    }
  }

  private func emptyHomeOption(_ title: LocalizedStringKey, icon: MemoraIcon,
                               action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.sm) {
        Image(icon: icon, size: 20)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 22, alignment: .center)
          .accessibilityHidden(true)
        Text(title)
          .font(typeSize.isAccessibilitySize ? MemoraTypography.caption : MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
      }
      .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private var backupReminderRow: some View {
    HStack(spacing: MemoraSpacing.sm) {
      Button {
        model.openBackupSettings()
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Image(icon: .externaldrive)
            .foregroundStyle(MemoraPalette.textSecondary)
          Text(lastExportedAt > 0 ? "30日以上バックアップしていません" : "バックアップがまだありません")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
          Spacer(minLength: 0)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("バックアップ画面を開きます")

      Button {
        noticeDismissedThisLaunch = true
        BackupPreferences.dismissHomeReminder(now: reminderNow)
        reminderDismissedUntil = reminderNow.addingTimeInterval(BackupPreferences.reminderInterval).timeIntervalSince1970
      } label: {
        Image(icon: .xmark, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("バックアップの通知を30日間閉じる")
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("home.backup.reminder")
  }

  private var upcomingRow: some View {
    UpcomingEventsRow(
      meetings: upcoming.meetings,
      todayMeetings: upcoming.todayMeetings,
      nowOverride: upcoming.previewNow,
      access: calendarAccess,
      connectDismissed: calendarConnectDismissed,
      onConnect: { isCalendarConnectionPresented = true },
      onDismissConnect: dismissCalendarConnectCard,
      onRecordInPerson: { meeting, context in
        Task { await model.startCapture(event: meeting, context: context) }
      },
      onRecordOnline: recordOnline,
      onRecord: {
        Task { await model.performCaptureMenuAction(.recording, projectID: model.visibleProjectID) }
      }
    )
    .sheet(isPresented: $isCalendarConnectionPresented) {
      CalendarConnectionSheet(
        onDismiss: { isCalendarConnectionPresented = false },
        onFinish: {
          Task { await upcoming.refresh() }
        },
        onOpenSettings: {
          isCalendarConnectionPresented = false
          if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
          }
        },
        onIOSCalendar: {
          let granted = await CalendarService.requestAccess()
          calendarAccess = CalendarService.access
          if granted { await upcoming.refresh() }
          return granted
        },
        onContentHeight: { height in
          calendarSheetHeight = min(max(height, 320), 720)
        }
      )
      .memoraSheet(MemoraSheetConfiguration(
        detents: typeSize.isAccessibilitySize ? [.large] : [.height(calendarSheetHeight)]))
    }
  }

  @ToolbarContentBuilder
  private var homeToolbar: some ToolbarContent {
    if isNoteSelectionMode {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
        ToolbarIconButton("選択を終了", icon: .xmark) { endNoteSelection() }
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          InteractionFeedback.shared.send(.selection)
          selectedMeetingIDs = Set(visibleHomeMeetings.map(\.id))
        } label: {
          Text("すべて")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.md)
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .memoraGlass(in: Capsule(), interactive: true, backed: false)
        .accessibilityLabel("すべて選ぶ")
      }
      .sharedBackgroundVisibility(.hidden)
    } else {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
        ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
      }
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
        RecorderStatusToolbarButton(compactWhenDisconnected: true)
      }
      if !typeSize.isAccessibilitySize {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
          ToolbarIconButton("ノートを検索", icon: .magnifyingglass) { isSearching = true }
        }
      }
    }
  }

  private func nightRecap(now: Date) -> (recap: JournalDailyRecap, segments: [MemoraDayLine.Segment])? {
    let calendar = Calendar.current
    let parts = calendar.dateComponents([.hour, .minute], from: now)
    let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    guard minutes >= recapTimeMinutes else { return nil }
    let hiddenIDs = JournalPreferences.ids(from: journalHiddenIDsValue)
    let visible = JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.ownTasks,
      events: [],
      includeRecordings: journalIncludeRecordings,
      includeCalendar: journalIncludeCalendar,
      includePhotos: journalIncludePhotos,
      hiddenIDs: hiddenIDs
    )
    let recap = JournalDailyRecap.build(
      date: now,
      meetings: visible.meetings,
      tasks: visible.tasks,
      entries: visible.entries,
      now: now,
      calendar: calendar,
      spaces: model.spaces,
      people: model.people,
      events: visible.events
    )
    guard recap.hasActivity else { return nil }
    let digest = JournalDigest.build(
      day: now,
      events: visible.events,
      entries: visible.entries,
      meetings: visible.meetings,
      tasks: visible.tasks,
      now: now,
      calendar: calendar,
      includeRecordings: journalIncludeRecordings,
      includeCalendar: journalIncludeCalendar,
      includePhotos: journalIncludePhotos,
      hiddenIDs: hiddenIDs
    )
    let talks = JournalDigest.timedTalks(from: digest.items, model: model, day: now, now: now, calendar: calendar)
    let plan = JournalDayLinePlan.timed(
      talks: talks,
      startHour: 8,
      endHour: 20,
      totalLength: 300,
      loop: 8,
      lineWidth: 2.2,
      minimumTalkShare: 0.10
    )
    let segments = plan.segments.isEmpty ? [MemoraDayLine.Segment(kind: .quiet, length: 300)] : plan.segments
    return (recap, segments)
  }

  private func openNightRecap(_ day: Date) {
    model.openSystemDestination(.journal)
    model.journalPath.append(.journalRecap(Calendar.current.startOfDay(for: day)))
  }

  private func finishHomePull() {
    guard pullProgress >= 0.99, !isRefreshingHome else {
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
        pullProgress = 0
      }
      return
    }
    isRefreshingHome = true
    InteractionFeedback.shared.send(.tap)
    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3)) {
      homePullPulse = true
    }
    Task { @MainActor in
      await model.refresh()
      await upcoming.refresh()
      withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3)) {
        homePullPulse = false
      }
      isRefreshingHome = false
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
        pullProgress = 0
      }
    }
  }

  private func dismissCalendarConnectCard() {
    calendarConnectDismissed = true
    InteractionFeedback.shared.send(.tap)
    calendarDismissNoticeTask?.cancel()
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      showsCalendarDismissedNotice = true
    }
    AccessibilityNotification.Announcement("カレンダーの案内を閉じました。あとから設定の連携サービスでつなげます。").post()
    calendarDismissNoticeTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(4))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : MemoraMotion.control) {
        showsCalendarDismissedNotice = false
      }
    }
  }

  @ViewBuilder
  private func homeNoticeRow(_ notice: HomeNotice,
                             night: (recap: JournalDailyRecap, segments: [MemoraDayLine.Segment])?,
                             anchorsTop: Bool) -> some View {
    switch notice {
    case .backup:
      backupReminderRow
        .homeTopAnchor(anchorsTop)
        .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                  bottom: MemoraSpacing.md, trailing: MemoraSpacing.screen))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    case .nextEvent, .calendarConnect, .noEventToday:
      upcomingRow
        .homeTopAnchor(anchorsTop)
        .memoraEnter()
        .listRowInsets(EdgeInsets(top: 0, leading: 0,
                                  bottom: MemoraSpacing.md, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    case .nightRecap:
      if let night {
        HomeJournalCard(recap: night.recap, segments: night.segments) {
          openNightRecap(noticeNow)
        }
        .homeTopAnchor(anchorsTop)
        .memoraEnter()
        .listRowInsets(EdgeInsets(top: 0, leading: 0,
                                  bottom: MemoraSpacing.md, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
      }
    }
  }

  @ViewBuilder
  private var upcomingCalendarRow: some View {
    upcomingRow
      .memoraEnter()
      .listRowInsets(EdgeInsets(top: defersCalendarRowForHelper ? MemoraSpacing.lg : 0, leading: 0,
                                bottom: MemoraSpacing.md, trailing: 0))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)
  }

  private var defersCalendarRowForHelper: Bool {
    typeSize.isAccessibilitySize && calendarAccess != .granted && !calendarConnectDismissed
  }

  @ViewBuilder
  private func firstRunContent(anchorsTop: Bool) -> some View {
    VStack(spacing: 0) {
      MemoraFirstRunGuide {
        Task { await model.performCaptureMenuAction(.recording, projectID: model.visibleProjectID) }
      }
      .memoraEnter()

      sampleOption
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xl)
        .memoraEnter()
    }
    .frame(maxWidth: .infinity)
    .frame(minHeight: max(0, homeListHeight - model.bottomContentClearance), alignment: .center)
    .homeTopAnchor(anchorsTop)
    .listRowInsets(EdgeInsets())
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
  }

  @ViewBuilder
  private var homeLoadingContent: some View {
    MemoraSkeleton(rowCount: 1)
      .homeTopAnchor()
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(height: 80)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .accessibilityRepresentation { Text("読み込み中") }
      .listRowInsets(EdgeInsets(top: 0, leading: ProjectLayout.horizontalInset,
                                bottom: 0, trailing: ProjectLayout.horizontalInset))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)

    Text("ノート")
      .font(MemoraTypography.sectionHeading)
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
      .listRowInsets(EdgeInsets(top: MemoraSpacing.xl, leading: ProjectLayout.horizontalInset,
                                bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)

    MemoraSkeleton(rowCount: 4)
      .accessibilityRepresentation { Text("読み込み中") }
      .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: ProjectLayout.horizontalInset,
                                bottom: MemoraSpacing.lg, trailing: ProjectLayout.horizontalInset))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)
  }

  @ViewBuilder
  private func minutesContent(_ groups: HomeMinutes.Groups, anchorsTop: Bool = false) -> some View {
    if groups.recent.isEmpty && groups.past.isEmpty {
      homeEmptyState
        .homeTopAnchor(anchorsTop)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: typeSize.isAccessibilitySize ? MemoraSpacing.xs : MemoraSpacing.section,
                                  leading: 0, bottom: MemoraSpacing.sm, trailing: 0))
      emptyHomeOptions
        .memoraEnter()
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                  bottom: MemoraSpacing.section, trailing: MemoraSpacing.screen))
    } else {
      minutesHeading
        .homeTopAnchor(anchorsTop)
      minuteList((groups.recent + groups.past).flatMap(\.meetings))
      if groups.hasMorePast, !isSearching {
        pastHistoryLink
      }
      allMinutesLink
    }
  }

  /// The detail grows out of the card it was opened from. Reduce Motion keeps
  /// the ordinary push instead.
  @ViewBuilder
  private func destinationView(_ route: LibraryRoute) -> some View {
    if reduceMotion {
      LibraryDestinationView(route: route)
    } else if let key = transitionKey(for: route) {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
        .navigationTransition(.zoom(sourceID: key, in: zoomNamespace))
    } else {
      LibraryDestinationView(route: route)
    }
  }

  private func transitionKey(for route: LibraryRoute) -> AnyHashable? {
    switch route {
    case .meeting(let id), .document(let id), .projectSource(let id), .space(let id):
      AnyHashable(id)
    case .sharedRecord(let id), .sharedProject(let id):
      AnyHashable(id)
    default:
      nil
    }
  }

  private func recordOnline(_ meeting: UpcomingMeeting, folderID: UUID?) {
    model.onlineMeetingCaptureSpaceID = folderID
    model.onlineMeetingCaptureEvent = meeting
    model.isOnlineMeetingCapturePresented = true
  }

  private var minutesHeading: some View {
    let sortLabel = HStack(spacing: MemoraSpacing.xs) {
      Text("日付順")
        .font(MemoraTypography.metadata.weight(.medium))
      Image(icon: .chevronDown, size: MemoraIconMetrics.accessory)
    }
    .foregroundStyle(MemoraPalette.textSecondary)
    .accessibilityHidden(true)

    return Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("ノート")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          sortLabel
        }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text("ノート")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: 0)
          sortLabel
        }
      }
    }
    .memoraEnter()
    .listRowInsets(EdgeInsets(top: MemoraSpacing.xl, leading: ProjectLayout.horizontalInset,
                              bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
  }

  private func minuteList(_ meetings: [Meeting]) -> some View {
    ForEach(Array(meetings.enumerated()), id: \.element.id) { index, meeting in
      minuteRow(meeting, showsDivider: index < meetings.count - 1)
    }
  }

  private var visibleHomeMeetings: [Meeting] {
    let request = model.homeSearchRequest(for: query)
    let groups = HomeMinutes.groups(filteredMeetings(for: request),
                                    pastLimit: isSearching ? nil : visiblePastCount)
    return (groups.recent + groups.past).flatMap(\.meetings)
  }

  private func beginNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = true
      selectedMeetingIDs = [id]
      model.isFileSelectionActive = true
    }
  }

  private func toggleNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    if selectedMeetingIDs.contains(id) { selectedMeetingIDs.remove(id) }
    else { selectedMeetingIDs.insert(id) }
  }

  private func selectNote(_ id: UUID) {
    if isNoteSelectionMode {
      if !selectedMeetingIDs.contains(id) { toggleNoteSelection(id) }
    } else {
      beginNoteSelection(id)
    }
  }

  private func endNoteSelection() {
    guard isNoteSelectionMode || model.isFileSelectionActive else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = false
      selectedMeetingIDs = []
      if model.isFileSelectionActive { model.isFileSelectionActive = false }
    }
  }

  private func deleteSelectedNotes() {
    guard !selectedMeetingIDs.isEmpty else { return }
    let ids = selectedMeetingIDs
    withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
      model.deleteMeetings(ids)
    }
    endNoteSelection()
  }

  private func minuteRow(_ meeting: Meeting, showsDivider: Bool) -> some View {
    let entry = LibraryEntry.meeting(meeting)
    let isSelected = selectedMeetingIDs.contains(meeting.id)
    return VStack(spacing: 0) {
      Button {
        if isNoteSelectionMode {
          toggleNoteSelection(meeting.id)
        } else {
          InteractionFeedback.shared.send(.tap)
          model.push(.meeting(meeting.id))
        }
      } label: {
        NoteListRow(
          meeting: meeting,
          folderName: primaryFolderName(meeting),
          folderTone: model.tone(for: meeting),
          isSelecting: isNoteSelectionMode,
          isSelected: isSelected,
          isNewArrival: meeting.id == newlyArrivedMeetingID,
          highlighted: meeting.id == newlyArrivedMeetingID && arrivalHighlight,
          onSelect: { selectNote(meeting.id) },
          drawsSelectionBackground: false
        )
          .memoraZoomSource(id: entry.transitionID, in: zoomNamespace,
                            surface: isNoteSelectionMode && isSelected
                              ? MemoraPalette.selection : MemoraPalette.background)
      }
      .buttonStyle(.plain)

      if showsDivider {
        MemoraRowDivider()
      }
    }
    .memoraEnter()
    .listRowInsets(EdgeInsets(top: 0, leading: ProjectLayout.horizontalInset,
                              bottom: 0, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(isNoteSelectionMode && isSelected ? MemoraPalette.selection : Color.clear)
    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
      Button(role: .destructive) {
        withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
          model.deleteMeeting(meeting.id)
        }
      } label: {
        Label("削除", icon: .trash)
      }
    }
    .swipeActions(edge: .leading, allowsFullSwipe: false) {
      if !isNoteSelectionMode {
        Button {
          beginNoteSelection(meeting.id)
        } label: {
          Label("選ぶ", icon: .checkmarkCircle)
        }
        .tint(MemoraPalette.action)
        .accessibilityLabel("選ぶ")
      }
    }
    .contextMenu {
      if isNoteSelectionMode {
        Button(isSelected ? "選択を解除" : "選択", icon: .checkmarkCircle) {
          toggleNoteSelection(meeting.id)
        }
      } else {
        Button("開く", icon: .arrowUpRightSquare) { model.push(.meeting(meeting.id)) }
        Button("選ぶ", icon: .checkmarkCircle) { beginNoteSelection(meeting.id) }
        Button("名前を変更", icon: .pencil) { renameTarget = meeting }
        Button("フォルダへ移動", icon: .folder) { moveTarget = meeting }
        Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
        Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
      }
    }
  }

  /// The next page of older records. Home stays fast without hiding the
  /// archive: this is bounded by the page size and すべてのノート remains.
  private var pastHistoryLink: some View {
    Button {
      visiblePastCount += HomeMinutes.pageSize
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        Text("過去のノートをさらに表示")
          .font(MemoraTypography.secondary.weight(.medium))
        Spacer(minLength: 0)
        Image(icon: .chevronDown, size: MemoraIconMetrics.accessory)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .memoraEnter()
    .listRowInsets(EdgeInsets(top: MemoraSpacing.sm, leading: ProjectLayout.horizontalInset,
                              bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
  }

  private var allMinutesLink: some View {
    NavigationLink(value: LibraryRoute.allMeetings) {
      HStack(spacing: MemoraSpacing.sm) {
        Text("すべてのノート")
          .font(MemoraTypography.secondary.weight(.medium))
        Spacer(minLength: 0)
        MemoraDisclosureArrow()
      }
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .navigationLinkIndicatorVisibility(.hidden)
    .memoraEnter()
    .listRowInsets(EdgeInsets(top: MemoraSpacing.sm, leading: ProjectLayout.horizontalInset,
                              bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
  }

  private var homeEmptyState: some View {
    VStack(spacing: typeSize.isAccessibilitySize ? MemoraSpacing.sm : MemoraSpacing.lg) {
      MemoraEmptyState(
        illustration: .minutes,
        title: "まだノートがありません",
        message: "会議を録音すると、文字起こしと\n要約がひとつにまとまります"
      )
      Button {
        Task { await model.performCaptureMenuAction(.recording, projectID: model.visibleProjectID) }
      } label: {
        Text("録音する")
          .frame(minWidth: MemoraSpacing.page * 2 + MemoraSpacing.xxl)
      }
      .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.page))
    }
    .memoraEmptyStateAppear()
  }

  /// The folder a row names. The leaf is enough for a row; the folder screen
  /// shows the whole path.
  private func primaryFolderName(_ meeting: Meeting) -> String? {
    guard let id = meeting.spaceID, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  /// Every record newest first, filtered only while searching. Matching runs
  /// off the main actor and only a result matching the active request is shown.
  private func filteredMeetings(for request: HomeSearchRequest) -> [Meeting] {
    guard CollectionSearch.hasQuery(request.query) else { return model.meetingsNewestFirst }
    guard completedHomeSearch == request else { return [] }
    let matches = Set(homeSearchMatches)
    return model.meetingsNewestFirst.filter { matches.contains($0.id) }
  }

  @MainActor
  private func runHomeSearch(_ request: HomeSearchRequest) async {
    guard CollectionSearch.hasQuery(request.query) else {
      if !homeSearchMatches.isEmpty { homeSearchMatches = [] }
      if completedHomeSearch != nil { completedHomeSearch = nil }
      return
    }
    let ids = await model.homeMeetingMatches(query: request.query)
    guard !Task.isCancelled,
          query == request.query,
          model.homeSearchRequest(for: request.query) == request else { return }
    homeSearchMatches = ids
    completedHomeSearch = request
  }
}


private struct HomeTopAnchorModifier: ViewModifier {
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

private extension View {
  /// Marks the first real row as the scroll-to-top target without adding an
  /// empty List row above the content.
  func homeTopAnchor(_ active: Bool = true) -> some View {
    modifier(HomeTopAnchorModifier(active: active))
  }
}
