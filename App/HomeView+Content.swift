import EventKit
import SwiftUI

extension HomeView {
  var emptyHomeOptions: some View {
    sampleOption
      .frame(maxWidth: .infinity, alignment: .center)
  }

  var sampleOption: some View {
    emptyHomeOption("要約済み音声のサンプルを見る", icon: .docText) {
      if !model.openSummarizedAudioSample() { sampleUnavailable = true }
    }
  }

  func emptyHomeOption(_ title: LocalizedStringKey, icon: MemoraIcon,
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

  var backupReminderRow: some View {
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

  var upcomingRow: some View {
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
  var homeToolbar: some ToolbarContent {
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

  func nightRecap(now: Date) -> (recap: JournalDailyRecap, segments: [MemoraDayLine.Segment])? {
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

  func openNightRecap(_ day: Date) {
    model.openSystemDestination(.journal)
    model.journalPath.append(.journalRecap(Calendar.current.startOfDay(for: day)))
  }

  func finishHomePull() {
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

  func dismissCalendarConnectCard() {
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
  func homeNoticeRow(_ notice: HomeNotice,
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
  var upcomingCalendarRow: some View {
    upcomingRow
      .memoraEnter()
      .listRowInsets(EdgeInsets(top: defersCalendarRowForHelper ? MemoraSpacing.lg : 0, leading: 0,
                                bottom: MemoraSpacing.md, trailing: 0))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)
  }

  var defersCalendarRowForHelper: Bool {
    typeSize.isAccessibilitySize && calendarAccess != .granted && !calendarConnectDismissed
  }

  @ViewBuilder
  func firstRunContent(anchorsTop: Bool) -> some View {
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
  var homeLoadingContent: some View {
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
  func minutesContent(_ groups: HomeMinutes.Groups, anchorsTop: Bool = false) -> some View {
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
  func destinationView(_ route: LibraryRoute) -> some View {
    if reduceMotion {
      LibraryDestinationView(route: route)
    } else if let key = transitionKey(for: route) {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
        .navigationTransition(.zoom(sourceID: key, in: zoomNamespace))
    } else {
      LibraryDestinationView(route: route)
    }
  }

  func transitionKey(for route: LibraryRoute) -> AnyHashable? {
    switch route {
    case .meeting(let id), .document(let id), .projectSource(let id), .space(let id):
      AnyHashable(id)
    case .sharedRecord(let id), .sharedProject(let id):
      AnyHashable(id)
    default:
      nil
    }
  }

  func recordOnline(_ meeting: UpcomingMeeting, folderID: UUID?) {
    model.onlineMeetingCaptureSpaceID = folderID
    model.onlineMeetingCaptureEvent = meeting
    model.isOnlineMeetingCapturePresented = true
  }

  var minutesHeading: some View {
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

  func minuteList(_ meetings: [Meeting]) -> some View {
    ForEach(Array(meetings.enumerated()), id: \.element.id) { index, meeting in
      minuteRow(meeting, showsDivider: index < meetings.count - 1)
    }
  }

  var visibleHomeMeetings: [Meeting] {
    let request = model.homeSearchRequest(for: query)
    let groups = HomeMinutes.groups(filteredMeetings(for: request),
                                    pastLimit: isSearching ? nil : visiblePastCount)
    return (groups.recent + groups.past).flatMap(\.meetings)
  }

  func beginNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = true
      selectedMeetingIDs = [id]
      model.isFileSelectionActive = true
    }
  }

  func toggleNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    if selectedMeetingIDs.contains(id) { selectedMeetingIDs.remove(id) }
    else { selectedMeetingIDs.insert(id) }
  }

  func selectNote(_ id: UUID) {
    if isNoteSelectionMode {
      if !selectedMeetingIDs.contains(id) { toggleNoteSelection(id) }
    } else {
      beginNoteSelection(id)
    }
  }

  func endNoteSelection() {
    guard isNoteSelectionMode || model.isFileSelectionActive else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = false
      selectedMeetingIDs = []
      if model.isFileSelectionActive { model.isFileSelectionActive = false }
    }
  }

  func deleteSelectedNotes() {
    guard !selectedMeetingIDs.isEmpty else { return }
    let ids = selectedMeetingIDs
    withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
      model.deleteMeetings(ids)
    }
    endNoteSelection()
  }

  func minuteRow(_ meeting: Meeting, showsDivider: Bool) -> some View {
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
  var pastHistoryLink: some View {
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

  var allMinutesLink: some View {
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

  var homeEmptyState: some View {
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
  func primaryFolderName(_ meeting: Meeting) -> String? {
    guard let id = meeting.spaceID, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  /// Every record newest first, filtered only while searching. Matching runs
  /// off the main actor and only a result matching the active request is shown.
  func filteredMeetings(for request: HomeSearchRequest) -> [Meeting] {
    guard CollectionSearch.hasQuery(request.query) else { return model.meetingsNewestFirst }
    guard completedHomeSearch == request else { return [] }
    let matches = Set(homeSearchMatches)
    return model.meetingsNewestFirst.filter { matches.contains($0.id) }
  }

  @MainActor
  func runHomeSearch(_ request: HomeSearchRequest) async {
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
