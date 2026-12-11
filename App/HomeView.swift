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
  @State private var upcoming = UpcomingMeetingStore()
  @State private var renameTarget: Meeting?
  @State private var moveTarget: Meeting?
  @State private var shareTarget: Meeting?
  @State private var query = ""
  @State private var isSearching = false
  @Namespace private var zoomNamespace
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model
    let groups = minuteGroups(for: filteredMeetings)

    return NavigationStack(path: $model.homePath) {
      List {
        if isSearching && !CollectionSearch.hasQuery(query) {
          CollectionSearchState(
            title: "議事録を検索",
            message: "タイトル、文字起こし、決定事項、タスクから探せます。",
            isEmbedded: true
          )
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
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
        } else {
        if !isSearching {
        if model.isRecording {
          ActiveRecordingStrip()
            .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                      bottom: MemoraSpacing.md, trailing: MemoraSpacing.screen))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }

        HomeDeviceRow()
          .listRowInsets(EdgeInsets(top: MemoraSpacing.sm, leading: ProjectLayout.horizontalInset,
                                    bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)

        // No placeholder card is left behind when no meeting is coming up.
        if !upcoming.meetings.isEmpty {
          upcomingRow
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: MemoraSpacing.lg, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }

        if model.hasSampleContent {
          SampleNoticeRow()
            .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                      bottom: MemoraSpacing.md, trailing: MemoraSpacing.screen))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }

        }
        minutesContent(groups)
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .memoraAppear()
      .background(MemoraPalette.background)
      .navigationTitle("ホーム")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { homeToolbar }
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "議事録を検索", selection: nil)
      .navigationDestination(for: LibraryRoute.self) { route in
        destinationView(route)
      }
      .refreshable {
        await model.refresh()
        await upcoming.refresh()
      }
      .task { await upcoming.refresh() }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        Task { await upcoming.refresh() }
      }
      .onChange(of: model.selectedTab) { _, tab in
        guard tab == .home else {
          isSearching = false
          return
        }
        Task { await upcoming.refresh() }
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
        ActivityView(items: [MeetingShareText.make(meeting: meeting, tasks: model.tasks)]) {}
      }
    }
  }

  private var upcomingRow: some View {
    UpcomingEventsRow(
      meetings: upcoming.meetings,
      onRecordInPerson: { meeting, context in
        Task { await model.startCapture(event: meeting, context: context) }
      },
      onRecordOnline: recordOnline
    )
  }

  @ToolbarContentBuilder
  private var homeToolbar: some ToolbarContent {
    ToolbarItem(placement: .topBarLeading) {
      ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
    }
    ToolbarItem(placement: .topBarTrailing) {
      RecorderStatusToolbarButton(compactWhenDisconnected: true)
    }
    if !typeSize.isAccessibilitySize {
      ToolbarItem(placement: .topBarTrailing) {
        ToolbarIconButton("議事録を検索", icon: .magnifyingglass) { isSearching = true }
      }
    }
  }

  @ViewBuilder
  private func minutesContent(_ groups: (recent: [MinuteGroup], past: [MinuteGroup])) -> some View {
    if groups.recent.isEmpty && groups.past.isEmpty {
      homeEmptyState
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: MemoraSpacing.section, leading: 0,
                                  bottom: MemoraSpacing.section, trailing: 0))
    } else {
      if !groups.recent.isEmpty {
        heading("最近の議事録")
        minuteSections(groups.recent)
      }
      if !groups.past.isEmpty {
        heading("過去の議事録")
        minuteSections(groups.past)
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

  private func heading(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.body.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
      .listRowInsets(EdgeInsets(top: MemoraSpacing.xl, leading: ProjectLayout.horizontalInset,
                                bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)
  }

  private func minuteSections(_ sections: [MinuteGroup]) -> some View {
    ForEach(sections) { section in
      Section {
        ForEach(section.meetings) { meeting in
          minuteRow(meeting)
        }
      } header: {
        Text(section.title)
          .font(MemoraTypography.secondary.weight(.medium))
          .foregroundStyle(MemoraPalette.textSecondary)
          .textCase(nil)
          .listRowInsets(EdgeInsets(top: 0, leading: ProjectLayout.horizontalInset,
                                    bottom: 0, trailing: ProjectLayout.horizontalInset))
      }
    }
  }

  private func minuteRow(_ meeting: Meeting) -> some View {
    let entry = LibraryEntry.meeting(meeting)
    return Button {
      InteractionFeedback.shared.send(.tap)
      model.push(.meeting(meeting.id))
    } label: {
      LibraryFileRow(entry: entry, folderName: primaryFolderName(meeting))
        .matchedTransitionSource(id: entry.transitionID, in: zoomNamespace)
    }
    .buttonStyle(.plain)
    .listRowInsets(EdgeInsets(top: 0, leading: ProjectLayout.horizontalInset,
                              bottom: 0, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
      Button(role: .destructive) {
        withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
          model.deleteMeeting(meeting.id)
        }
      } label: {
        Label("削除", icon: .trash)
      }
    }
    .contextMenu {
      Button("開く", icon: .arrowUpRightSquare) { model.push(.meeting(meeting.id)) }
      Button("名前を変更", icon: .pencil) { renameTarget = meeting }
      Button("フォルダへ移動", icon: .folder) { moveTarget = meeting }
      Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
      Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
    }
  }

  private var allMinutesLink: some View {
    NavigationLink(value: LibraryRoute.allMeetings) {
      HStack(spacing: MemoraSpacing.sm) {
        Text("すべての議事録")
          .font(MemoraTypography.secondary.weight(.medium))
        Spacer(minLength: 0)
        Image(icon: .chevronRight, size: 12)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .listRowInsets(EdgeInsets(top: MemoraSpacing.sm, leading: ProjectLayout.horizontalInset,
                              bottom: MemoraSpacing.sm, trailing: ProjectLayout.horizontalInset))
    .listRowSeparator(.hidden)
    .listRowBackground(Color.clear)
  }

  private var homeEmptyState: some View {
    MemoraEmptyState(
      icon: .docText,
      title: "議事録はまだありません",
      message: "会議を録音すると、文字起こしと要約が一つの議事録になります。",
      actionTitle: "録音する",
      actionIcon: .waveform
    ) {
      Task { await model.performCaptureMenuAction(.recording, projectID: model.visibleProjectID) }
    }
  }

  /// The folder a row names. The leaf is enough for a row; the folder screen
  /// shows the whole path.
  private func primaryFolderName(_ meeting: Meeting) -> String? {
    guard let id = meeting.spaceID, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  /// Recent means today and yesterday; everything older is past. The two lists
  /// never repeat a meeting.
  private var filteredMeetings: [Meeting] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let meetings = model.meetings.sorted { $0.createdAt > $1.createdAt }
    guard !trimmed.isEmpty else { return meetings }
    return meetings.filter { meeting in
      if model.searchText(for: meeting).localizedStandardContains(trimmed) { return true }
      let folderNames = meeting.folderIDs.compactMap { model.space(id: $0)?.name }
      return folderNames.contains { $0.localizedStandardContains(trimmed) }
    }
  }

  private func minuteGroups(for meetings: [Meeting]) -> (recent: [MinuteGroup], past: [MinuteGroup]) {
    let calendar = Calendar.current
    var recent: [MinuteGroup] = []
    var past: [MinuteGroup] = []
    for meeting in meetings {
      let isRecent = calendar.isDateInToday(meeting.createdAt) || calendar.isDateInYesterday(meeting.createdAt)
      let title = groupTitle(for: meeting.createdAt, calendar: calendar)
      if isRecent {
        append(meeting, to: &recent, title: title)
      } else {
        append(meeting, to: &past, title: title)
      }
    }
    return (recent, past)
  }

  private func append(_ meeting: Meeting, to groups: inout [MinuteGroup], title: String) {
    if let index = groups.firstIndex(where: { $0.title == title }) {
      groups[index].meetings.append(meeting)
    } else {
      groups.append(MinuteGroup(title: title, meetings: [meeting]))
    }
  }

  private func groupTitle(for date: Date, calendar: Calendar) -> String {
    if calendar.isDateInToday(date) { return "今日" }
    if calendar.isDateInYesterday(date) { return "昨日" }
    if calendar.isDate(date, equalTo: .now, toGranularity: .weekOfYear) { return "今週" }
    return "それ以前"
  }
}

/// One date heading on Home.
private struct MinuteGroup: Identifiable {
  var id: String { title }
  var title: String
  var meetings: [Meeting]
}
