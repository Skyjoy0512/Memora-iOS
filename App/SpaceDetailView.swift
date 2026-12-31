import SwiftUI

/// One folder: an overview of what is decided, open, due and recent, then its
/// files, the chat that reads them, and the artifacts made from them.
struct SpaceDetailView: View {
  @Environment(MemoraModel.self) var model
  @Environment(\.dismiss) var dismiss
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @Environment(\.dynamicTypeSize) var typeSize
  @Environment(\.scenePhase) var scenePhase
  var spaceID: UUID
  var zoomNamespace: Namespace.ID?

  @State var selectedTab = ProjectWorkspaceTab.overview
  @State var isHeaderNameVisible = true
  @State var isCoverVisible = true
  @State var coverHeight: CGFloat = 0
  @State var calendarAccess = CalendarService.access
  @State var upcoming = UpcomingMeetingStore()
  @State var query = ""
  @State var isSearching = false
  @State var ownsWorkspaceSearch = false
  @State var isFolderCreationPresented = false
  @State var subfolderCreationParent: MemoraSpace?
  @State var renameFolderTarget: MemoraSpace?
  @State var iconPickerTarget: MemoraSpace?
  @State var moveFolderTarget: MemoraSpace?
  @State var isAddFromLibraryPresented = false
  @State var isSourceIntakePresented = false
  @State var moveEntryTarget: FolderTarget?
  @State var relocateEntryTarget: FolderTarget?
  @State var shareTarget: Meeting?
  @State var noteSharePayload: NoteSharePayload?
  @State var isNoteDeleteConfirmationPresented = false
  @State var openSwipeRow: String?
  @State var isSelectionMode = false
  @State var selectedTargets: Set<FolderTarget> = []
  @State var folderSearchState = SearchResultState<FolderSearchRequest, LibraryEntry>()
  @State var bulkAction: BulkFolderAction?
  @State var bulkActionFailure = false
  @State var isRenaming = false
  @State var isImportingAIHistory = false
  @State var aiPrompt: ProjectAIPrompt?
  @State var renamingChat: ProjectChatThread?
  @State var chatPendingDeletion: ProjectChatThread?
  @State var isChatDeletionPresented = false
  @State var isKnowledgeOverviewPresented = false
  @State var settingsTarget: MemoraSpace?
  @State var createdPage: MemoraDocument?
  @State var pageCreationFailed = false

  var body: some View {
    let request = folderSearchRequest
    if let space = model.space(id: spaceID) {
      workspaceScroll(space, request: request)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: selectedTab)
      .background(MemoraPalette.background)
      .memoraScreenEntrance()
      .onAppear {
        model.noteProjectUsed(space.id)
        syncWorkspaceTab()
      }
      .navigationTitle(isSelectionMode ? "\(selectedTargets.count)件を選択" : space.name)
      .navigationBarTitleDisplayMode(.inline)
      .memoraBackButton()
      .toolbar { toolbar(space) }
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: searchPrompt,
        selection: isSelectionMode ? (selectedTargets.count, endSelection) : nil)
      .task(id: request) {
        await runFolderSearch(request)
      }
      .task { await refreshOverviewCalendar() }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        Task { await refreshOverviewCalendar() }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if isSelectionMode { selectionBar }
      }
      .sheet(isPresented: $isKnowledgeOverviewPresented) {
        KnowledgeOverviewView(folderID: spaceID)
      }
      .sheet(isPresented: $isFolderCreationPresented) {
        FolderCreationSheet(parentID: spaceID)
      }
      .sheet(item: $subfolderCreationParent) { parent in
        FolderCreationSheet(parentID: parent.id)
      }
      .sheet(item: $renameFolderTarget) { folder in
        RenameSpaceSheet(space: folder)
      }
      .sheet(item: $iconPickerTarget) { folder in
        FolderIconPickerSheet(space: folder)
      }
      .sheet(item: $moveFolderTarget) { folder in
        MoveFolderSheet(folder: folder)
      }
      .sheet(isPresented: $isAddFromLibraryPresented) {
        ProjectFilePickerSheet(spaceID: spaceID)
      }
      .sheet(isPresented: $isSourceIntakePresented) {
        ProjectSourceIntakeSheet(projectID: spaceID)
      }
      .sheet(item: $moveEntryTarget) { target in
        FolderPickerSheet(target: target, initialMode: .add)
      }
      .sheet(item: $relocateEntryTarget) { target in
        FolderPickerSheet(target: target, initialMode: .move)
      }
      .sheet(item: $shareTarget) { meeting in
        NoteShareSheet(meeting: meeting)
      }
      .sheet(item: $noteSharePayload) { payload in
        ActivityView(items: payload.items) { _ in }
      }
      .alert("\(selectedMeetingIDs.count)件のノートを削除しますか？",
             isPresented: $isNoteDeleteConfirmationPresented) {
        Button("削除", role: .destructive) {
          let ids = selectedMeetingIDs
          withAnimation(reduceMotion ? nil : MemoraMotion.screen) { model.deleteMeetings(ids) }
          endSelection()
        }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("選んだノートを「最近削除した項目」に移します。元に戻せます。")
      }
      .sheet(item: $bulkAction) { action in
        FolderSelectionSheet(
          title: action.title,
          message: action == .move
            ? "選んだファイルの保存先をこのフォルダへ変更します。"
            : "選んだファイルを選んだフォルダから外します。ファイルは削除しません。",
          includesUnfiled: action == .move
        ) { destination in
          applyBulk(action, destination: destination)
        }
      }
      .sheet(isPresented: $isImportingAIHistory) { AIHistoryImportSheet(spaceID: spaceID) }
      .sheet(item: $createdPage) { page in
        DocumentEditSheet(document: page)
      }
      .sheet(item: $aiPrompt) { prompt in
        AIQuestionView(scope: .space(space.id), askingQuestion: prompt.question)
      }
      .sheet(item: $renamingChat) { thread in
        ProjectChatRenameSheet(thread: thread)
      }
      .confirmationDialog("このチャットを削除しますか？", isPresented: $isChatDeletionPresented,
                          titleVisibility: .visible) {
        Button("削除", role: .destructive) { deletePendingChat(in: spaceID) }
        Button("やめる", role: .cancel) { chatPendingDeletion = nil }
      } message: {
        Text("会話だけを削除します。ファイルやフォルダは削除しません。")
      }
      .alert("ページを保存できませんでした", isPresented: $pageCreationFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
      .alert("一括操作を完了できませんでした", isPresented: $bulkActionFailure) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存できなかったため、選択したファイルの所属は変更していません。選択はそのままです。もう一度お試しください。")
      }
      .onChange(of: canEditProjectChats) { _, canEdit in
        guard !canEdit else { return }
        renamingChat = nil
        chatPendingDeletion = nil
        isChatDeletionPresented = false
      }
      .onChange(of: isSearching) { _, searching in
        ownsWorkspaceSearch = searching
      }
      .onChange(of: model.activeNavigationPath) { previousPath, currentPath in
        endWorkspaceSearchWhenLeavingRoute(from: previousPath, to: currentPath)
      }
      .onChange(of: model.selectedTab) { previousTab, _ in
        guard previousTab == .library else { return }
        endWorkspaceSearchWhenLeaving()
      }
      .onChange(of: model.sidebarSearchRequest) { _, request in
        guard request != nil, isTopWorkspaceRoute, !model.isToolsPresented else { return }
        isSearching = true
      }
      .onDisappear { endWorkspaceSearchWhenLeaving() }
      .memoraCoverBar(isCoverVisible ? model.tone(for: space) : nil)
    } else {
      MemoraEmptyState(illustration: .gone, title: "フォルダが見つかりません",
        message: "削除されたか、このiPhoneの保存先にありません。")
    }
  }

  // MARK: - Search helpers

  var searchPrompt: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダを検索"
    case .chat: "チャット名を検索"
    case .documents: "成果物を検索"
    }
  }

  var searchScopeTitle: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダを検索"
    case .chat: "チャットを検索"
    case .documents: "成果物を検索"
    }
  }

  var searchScopeMessage: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダとサブフォルダのノート・資料のタイトルと本文から探せます。"
    case .chat: "チャット名と最後のメッセージから探せます。"
    case .documents: "成果物のタイトルと短いプレビューから探せます。"
    }
  }

  func matchesChat(_ thread: ProjectChatThread, query: String) -> Bool {
    CollectionSearch.matches(query, fields: [thread.title, chatPreview(thread)])
  }

  func chatPreview(_ thread: ProjectChatThread) -> String {
    if let text = thread.messages.last?.text.trimmingCharacters(in: .whitespacesAndNewlines),
       !text.isEmpty {
      return String(text.replacingOccurrences(of: "\n", with: " ").prefix(120))
    }
    return "まだメッセージはありません"
  }

  func isDocument(_ entry: LibraryEntry) -> Bool {
    if case .document = entry { return true }
    return false
  }

  func folderTarget(for entry: LibraryEntry) -> FolderTarget? {
    switch entry {
    case .meeting(let meeting): .meeting(meeting.id)
    case .document(let document): .document(document.id)
    case .source(let source): .source(source.id)
    }
  }

  var folderSearchRequest: FolderSearchRequest {
    let source = model.sourceSearchRequest(for: query)
    return FolderSearchRequest(query: query, sourceRequest: source,
      revision: model.collectionSearchRevision, mediaRevision: model.mediaSearchRevision,
      folderID: spaceID)
  }

  func isCurrentFolderSearch(_ request: FolderSearchRequest) -> Bool {
    !Task.isCancelled
      && folderSearchRequest == request
      && model.sourceSearchRequest(for: request.query) == request.sourceRequest
      && model.collectionSearchRevision == request.revision
      && model.mediaSearchRevision == request.mediaRevision
      && model.space(id: request.folderID) != nil
  }

  @MainActor
  func runFolderSearch(_ request: FolderSearchRequest) async {
    let start = Date()
    let trimmed = request.query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard CollectionSearch.hasQuery(trimmed), let space = model.space(id: request.folderID) else {
      folderSearchState.clear()
      return
    }
    let scope = model.descendantFolderIDs(of: space.id)
    async let sources = model.matchingSourceIDs(query: trimmed, folderScope: scope)
    let localRefs = await model.localLibraryMatches(
      query: trimmed, folderScope: scope, includesDocuments: false)
    guard isCurrentFolderSearch(request) else { return }
    let localStartedAt = Date()
    let localOrdered = localRefs.sorted(by: LibraryEntryRef.newestFirst)
    let localEntries = localOrdered.compactMap { model.libraryEntry(for: $0) }
    guard isCurrentFolderSearch(request) else { return }
    folderSearchState.publishLocal(request: request, refs: localOrdered, entries: localEntries)
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "検索（フォルダ初期表示）",
      milliseconds: Date.now.timeIntervalSince(localStartedAt) * 1_000,
      count: localEntries.count
    )
    PerformanceLog.recordFromAnyThread(
      "検索（初期表示）",
      milliseconds: Date.now.timeIntervalSince(start) * 1_000,
      count: localEntries.count
    )
    #endif

    let sourceIDs = await sources
    guard !Task.isCancelled, isCurrentFolderSearch(request) else { return }
    let mergeStartedAt = Date()
    let photoIDs = model.photoRecordIDs(matching: trimmed)
    var seen = Set(localOrdered)
    var additions: [LibraryEntryRef] = []
    for id in photoIDs {
      guard let meeting = model.meeting(id: id),
            meeting.folderIDs.contains(where: scope.contains),
            let ref = model.libraryEntryRef(kind: .meeting, id: id),
            seen.insert(ref).inserted else { continue }
      additions.append(ref)
    }
    for id in sourceIDs {
      guard let source = model.source(id: id),
            source.folderIDs.contains(where: scope.contains),
            let ref = model.libraryEntryRef(kind: .source, id: id),
            seen.insert(ref).inserted else { continue }
      additions.append(ref)
    }
    let sortStartedAt = Date()
    let ordered = additions.isEmpty ? localOrdered : localOrdered.mergedNewestFirst(with: additions)
    let sortMilliseconds = Date.now.timeIntervalSince(sortStartedAt) * 1_000
    let entries: [LibraryEntry]
    if additions.isEmpty, let snapshot = folderSearchState.visible(for: request) {
      entries = snapshot.entries
    } else {
      entries = ordered.compactMap { model.libraryEntry(for: $0) }
    }
    let mergeMilliseconds = Date.now.timeIntervalSince(mergeStartedAt) * 1_000
    guard isCurrentFolderSearch(request) else { return }
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "検索（フォルダ照合）",
      milliseconds: mergeMilliseconds,
      count: entries.count
    )
    PerformanceLog.recordFromAnyThread(
      "検索（並べ替え）",
      milliseconds: sortMilliseconds,
      count: ordered.count
    )
    #endif
    folderSearchState.publishFinal(request: request, refs: ordered, entries: entries)
  }

  func entryFolderName(_ entry: LibraryEntry) -> String? {
    guard let id = entry.folderIDs.first, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  func documentSpaceName(_ document: MemoraDocument) -> String? {
    guard let id = document.spaceID, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  // MARK: - Selection

  func beginSelectionMode(with target: FolderTarget? = nil) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      selectedTab = .files
      isSelectionMode = true
      selectedTargets = target.map { [$0] } ?? []
      model.isFileSelectionActive = true
    }
  }

  func toggleSelection(_ target: FolderTarget) {
    InteractionFeedback.shared.send(.selection)
    if selectedTargets.contains(target) { selectedTargets.remove(target) }
    else { selectedTargets.insert(target) }
  }

  func endSelection() {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isSelectionMode = false
      selectedTargets = []
      model.isFileSelectionActive = false
    }
  }

  var selectedMeetingIDs: Set<UUID> {
    Set(selectedTargets.compactMap { target in
      if case .meeting(let id) = target { return id }
      return nil
    })
  }

  var allSelectedAreNotes: Bool {
    !selectedTargets.isEmpty && selectedTargets.allSatisfy { target in
      if case .meeting = target { return true }
      return false
    }
  }

  var selectionBar: some View {
    Group {
      if allSelectedAreNotes {
        NoteSelectionBar(
          count: selectedMeetingIDs.count,
          onMove: { bulkAction = .move },
          onShare: {
            if let payload = NoteSelectionActions.sharePayload(for: selectedMeetingIDs, in: model) {
              noteSharePayload = payload
            }
          },
          onAsk: {
            let ids = selectedMeetingIDs
            endSelection()
            NoteSelectionActions.ask(about: ids, in: model)
          },
          onDelete: { isNoteDeleteConfirmationPresented = true }
        )
      } else {
        HStack(spacing: MemoraSpacing.sm) {
          selectionAction("移動", icon: .arrowUpRightSquare, isEnabled: !selectedTargets.isEmpty) {
            bulkAction = .move
          }
          selectionAction("フォルダから外す", icon: .tray, isEnabled: !selectedTargets.isEmpty) {
            bulkAction = .remove
          }
          selectionAction("削除", icon: .trash, isDestructive: true,
                         isEnabled: !selectedMeetingIDs.isEmpty && selectedMeetingIDs.count == selectedTargets.count) {
            let ids = selectedMeetingIDs
            model.deleteMeetings(ids)
            endSelection()
          }
        }
        .padding(MemoraSpacing.sm)
        .memoraGlass(in: Capsule())
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.sm)
        .background(MemoraPalette.background, ignoresSafeAreaEdges: .bottom)
        .transition(.move(edge: .bottom).combined(with: .opacity))
      }
    }
  }

  func selectionAction(
    _ title: String,
    icon: MemoraIcon,
    isDestructive: Bool = false,
    isEnabled: Bool,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      VStack(spacing: MemoraSpacing.xs) {
        Image(icon: icon, size: MemoraIconMetrics.glyph)
        Text(title)
          .font(MemoraTypography.metadata.weight(.medium))
          .lineLimit(1)
      }
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
      .foregroundStyle(isDestructive ? AnyShapeStyle(MemoraPalette.danger) : AnyShapeStyle(MemoraPalette.textPrimary))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled)
    .accessibilityValue("\(selectedTargets.count)件を選択")
  }

  func applyBulk(_ action: BulkFolderAction, destination: UUID?) {
    guard !selectedTargets.isEmpty else { return }
    let succeeded: Bool
    switch action {
    case .move:
      succeeded = model.handlingPersistenceFailureLocally {
        model.moveEntries(selectedTargets, to: destination)
      }
    case .remove:
      guard let destination else {
        bulkActionFailure = true
        InteractionFeedback.shared.send(.error)
        return
      }
      succeeded = model.handlingPersistenceFailureLocally {
        model.removeEntries(selectedTargets, from: destination)
      }
    }
    guard succeeded else {
      bulkActionFailure = true
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    endSelection()
  }

  // MARK: - Actions

  var canEditFolder: Bool {
    model.currentTeamID == nil && !model.isStoreProtected && !model.isRestoring
  }

  var canEditProjectChats: Bool { canEditFolder }

  var parentPath: String? {
    let path = model.folderPath(spaceID).dropLast()
    guard !path.isEmpty else { return nil }
    return path.map(\.name).joined(separator: " / ")
  }

  /// This folder detail is the visible Library destination.
  var isTopWorkspaceRoute: Bool {
    model.selectedTab == .library && model.libraryPath.last == .space(spaceID)
  }

  func startRecording() {
    guard let context = LocalImportContext(projectID: spaceID, in: model) else { return }
    Task { await model.startCapture(spaceID: spaceID, context: context) }
  }

  func syncWorkspaceTab() {
    model.activeFolderWorkspaceID = spaceID
    model.activeFolderWorkspaceTab = selectedTab
  }

  func createPage() {
    guard let page = model.createPage(projectID: spaceID) else {
      pageCreationFailed = true
      return
    }
    createdPage = page
  }

  func beginRenamingChat(_ thread: ProjectChatThread) {
    guard canEditProjectChats, model.space(id: spaceID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == spaceID else { return }
    renamingChat = current
  }

  func beginDeletingChat(_ thread: ProjectChatThread) {
    guard canEditProjectChats, model.space(id: spaceID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == spaceID else { return }
    chatPendingDeletion = current
    isChatDeletionPresented = true
  }

  func deletePendingChat(in projectID: UUID) {
    guard canEditProjectChats, model.space(id: projectID) != nil,
          let pending = chatPendingDeletion,
          let current = model.projectChat(id: pending.id),
          current.projectID == projectID else {
      chatPendingDeletion = nil
      return
    }
    _ = model.deleteProjectChat(current.id)
    chatPendingDeletion = nil
  }

  /// A search field belongs to the route that opened it. Leaving through a
  /// value route closes only this view's search.
  func endWorkspaceSearchWhenLeavingRoute(from previous: [LibraryRoute],
                                                  to current: [LibraryRoute]) {
    guard previous.last == .space(spaceID), current.last != .space(spaceID) else { return }
    endWorkspaceSearchWhenLeaving()
  }

  func endWorkspaceSearchWhenLeaving() {
    guard ownsWorkspaceSearch || isSearching else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      ownsWorkspaceSearch = false
      query = ""
      isSearching = false
      if model.isSearchActive { model.isSearchActive = false }
    }
  }
}

/// The bulk actions a folder selection can start.
enum BulkFolderAction: String, Identifiable {
  case move
  case remove

  var id: String { rawValue }

  var title: String {
    switch self {
    case .move: "移動先のフォルダ"
    case .remove: "外すフォルダ"
    }
  }
}

/// A top anchor for returning to the folder header when switching sections.
enum WorkspaceScrollTarget: Hashable {
  case top
}

/// One question the folder hands to Ask AI, fixed before the sheet opens.
struct ProjectAIPrompt: Identifiable {
  var id: String
  var question: String
}
