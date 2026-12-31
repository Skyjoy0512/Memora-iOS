import SwiftUI

/// One folder: an overview of what is decided, open, due and recent, then its
/// files, the chat that reads them, and the artifacts made from them.
struct SpaceDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase
  var spaceID: UUID
  var zoomNamespace: Namespace.ID?

  @State private var selectedTab = ProjectWorkspaceTab.overview
  @State private var isHeaderNameVisible = true
  @State private var isCoverVisible = true
  @State private var coverHeight: CGFloat = 0
  @State private var calendarAccess = CalendarService.access
  @State private var upcoming = UpcomingMeetingStore()
  @State private var query = ""
  @State private var isSearching = false
  @State private var ownsWorkspaceSearch = false
  @State private var isFolderCreationPresented = false
  @State private var subfolderCreationParent: MemoraSpace?
  @State private var renameFolderTarget: MemoraSpace?
  @State private var iconPickerTarget: MemoraSpace?
  @State private var moveFolderTarget: MemoraSpace?
  @State private var isAddFromLibraryPresented = false
  @State private var isSourceIntakePresented = false
  @State private var moveEntryTarget: FolderTarget?
  @State private var relocateEntryTarget: FolderTarget?
  @State private var shareTarget: Meeting?
  @State private var noteSharePayload: NoteSharePayload?
  @State private var isNoteDeleteConfirmationPresented = false
  @State private var openSwipeRow: String?
  @State private var isSelectionMode = false
  @State private var selectedTargets: Set<FolderTarget> = []
  @State private var folderSearchState = SearchResultState<FolderSearchRequest, LibraryEntry>()
  @State private var bulkAction: BulkFolderAction?
  @State private var bulkActionFailure = false
  @State private var isRenaming = false
  @State private var isImportingAIHistory = false
  @State private var aiPrompt: ProjectAIPrompt?
  @State private var renamingChat: ProjectChatThread?
  @State private var chatPendingDeletion: ProjectChatThread?
  @State private var isChatDeletionPresented = false
  @State private var isKnowledgeOverviewPresented = false
  @State private var settingsTarget: MemoraSpace?
  @State private var createdPage: MemoraDocument?
  @State private var pageCreationFailed = false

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

  // MARK: - Toolbar

  @ToolbarContentBuilder
  private func toolbar(_ space: MemoraSpace) -> some ToolbarContent {
    if !isSelectionMode {
      ToolbarItem(placement: .principal) {
        if isHeaderNameVisible && isCoverVisible {
          Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityLabel(space.name)
            .accessibilityAddTraits(.isHeader)
        } else {
          Text(space.name)
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("folder.workspace.navTitle")
        }
      }
    }

    ToolbarActionItem(usesSystemBackground: false) {
      ToolbarIconButton("検索", icon: .magnifyingglass) { isSearching = true }
        .accessibilityHint(Text(searchPrompt))
    }

    ToolbarMenuActionItem {
      Menu {
        Menu {
          Button("サブフォルダを作成", icon: .folderBadgePlus) {
            isFolderCreationPresented = true
          }
          .disabled(model.folderDepth(space.id) >= MemoraModel.maximumFolderDepth)
          Button("ライブラリから追加", icon: .docOnDoc) { isAddFromLibraryPresented = true }
            .disabled(!canEditFolder)
          Button("ファイル・リンク・写真", icon: .paperclip) { isSourceIntakePresented = true }
            .disabled(!canEditFolder)
          Button("新しいチャット", icon: .chatBubble) {
            if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
          }
          .disabled(!canEditFolder)
          Button("AIに作ってもらう", icon: .docText) {
            aiPrompt = ProjectAIPrompt(
              id: "documents",
              question: "このフォルダの記録から資料を作って")
          }
          Button("決まっていないことを質問", icon: .chatBubble) {
            aiPrompt = ProjectAIPrompt(
              id: "open-questions",
              question: "このフォルダでまだ決まっていないことは？")
          }
          Button("Ask AIの履歴から追加", icon: .clockArrowCirclepath) {
            isImportingAIHistory = true
          }
          .disabled(!canEditProjectChats)
        } label: {
          Label("追加", icon: .plus)
        }
        Divider()
        Button("フォルダの設定", icon: .gearshape) { settingsTarget = space }
        Button(space.isFavorite == true ? "お気に入りを解除" : "お気に入り", icon: .starFill) {
          model.setFolderFavorite(space.id, isFavorite: space.isFavorite != true)
        }
        Button("名前を変更", icon: .pencil) { isRenaming = true }
        Button("色と図柄を変更", icon: .paintpalette) { iconPickerTarget = space }
        Button("移動", icon: .arrowUpRightSquare) { moveFolderTarget = space }
        NavigationLink("自動追加ルール", value: LibraryRoute.folderRules(space.id))
        NavigationLink("関連タスク", value: LibraryRoute.projectTasks(space.id))
        Toggle("サブフォルダもAIで参照", isOn: Binding(
          get: { space.includesSubfoldersInAI != false },
          set: { model.setFolderIncludesSubfoldersInAI(space.id, $0) }
        ))
        .toggleStyle(.button)
        Button("チームで共有", icon: .personBadgePlus) {
          Task { await model.shareSpaceWithTeam(space.id) }
        }
        if !isSelectionMode {
          Button("選択", icon: .checkmarkCircle) { beginSelectionMode() }
        }
        Divider()
        Button("削除", icon: .trash, role: .destructive) {
          if model.deleteFolder(space.id) { dismiss() }
        }
          .disabled(!canEditFolder)
      } label: {
        ToolbarMenuGlyph("その他", icon: .ellipsis)
      }
    }
  }

  // MARK: - Content

  private func workspaceScroll(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        // The summary and knowledge line scroll away with the content while
        // the folder's section switcher stays pinned and operable below the
        // navigation bar. Native pinning avoids custom scroll state and private
        // visibility thresholds.
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
          VStack(alignment: .leading, spacing: 0) {
            workspaceIntro(space)
          }
          .id(WorkspaceScrollTarget.top)
          Section {
            // Keeps the old 8 pt breathing room between the section picker and
            // the first content row.
            Color.clear.frame(height: MemoraSpacing.sm)
            workspaceBody(space, request: request)
          } header: {
            MemoraSectionPicker(items: ProjectWorkspaceTab.visibleOrder, selection: $selectedTab,
                                title: \.title, compact: true)
              .padding(.vertical, MemoraSpacing.md)
              .frame(maxWidth: .infinity, alignment: .leading)
              .background(MemoraPalette.background)
              .accessibilityIdentifier("folder.workspace.sections")
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, model.bottomContentClearance)
        .frame(maxWidth: .infinity)
      }
      .tracksRootTabScroll()
      .memoraTracksCover(height: $coverHeight, isVisible: $isCoverVisible)
      .scrollIndicators(.visible)
      .sheet(item: $settingsTarget) { folder in
        FolderSettingsSheet(space: folder)
      }
      .onChange(of: selectedTab) { _, _ in
        syncWorkspaceTab()
        scrollWorkspaceToTop(proxy)
      }
      .onChange(of: isSearching) { _, _ in scrollWorkspaceToTop(proxy) }
    }
  }

  /// Cached by the model, so the cover and the rows read the same snapshot.
  private var folderOverview: FolderOverview {
    model.folderOverview(
      forFolder: spaceID,
      upcomingMeetings: calendarAccess == .granted ? upcoming.meetings : [],
      calendarAllowed: calendarAccess == .granted
    )
  }

  /// The folder identity scrolls away on downward scroll while the section
  /// switcher stays pinned below the navigation bar. The overview carries its
  /// own knowledge sections, so the compact knowledge line only remains on the
  /// other tabs.
  @ViewBuilder
  private func workspaceIntro(_ space: MemoraSpace) -> some View {
    FolderWorkspaceHeader(
      space: space,
      summary: model.folderSummaries()[space.id],
      tone: model.tone(for: space),
      parentPath: parentPath,
      isTall: selectedTab == .overview && !isSearching,
      standing: selectedTab == .overview ? folderOverview.standing : nil,
      onNameVisibilityChange: { visible in
        if isHeaderNameVisible != visible { isHeaderNameVisible = visible }
      },
      onCoverHeightChange: { height in
        if coverHeight != height { coverHeight = height }
      }
    )
    // The cover reaches both edges of the screen.
    .padding(.horizontal, -MemoraSpacing.screen)
  }

  @ViewBuilder
  private func workspaceBody(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
    if isSearching && !CollectionSearch.hasQuery(query) {
      CollectionSearchState(title: searchScopeTitle, message: searchScopeMessage, isEmbedded: true)
    } else if selectedTab == .overview {
      if isSearching && CollectionSearch.hasQuery(query) {
        filesContent(space, request: request)
      } else {
        let overview = folderOverview
        FolderOverviewContent(
          overview: overview,
          isEmptyFolder: model.folderSummaries()[spaceID].isEmpty,
          onCompleteTask: { model.toggleTask($0) },
          onOpenTasks: { model.push(.projectTasks(spaceID)) },
          onOpenKnowledge: { isKnowledgeOverviewPresented = true },
          onOpenSubfolder: { id in model.push(.space(id)) },
          onOpenFile: { file in
            switch file.ref.kind {
            case .meeting: model.push(.meeting(file.ref.id))
            case .source: model.push(.projectSource(file.ref.id))
            case .document: model.push(.document(file.ref.id))
            }
          },
          onOpenFiles: {
            selectedTab = .files
          },
          onRecord: { startRecording() }
        )
      }
    } else {
      switch selectedTab {
      case .overview:
        EmptyView()
      case .files, .sources, .images:
        filesContent(space, request: request)
      case .chat:
        chatContent(space)
      case .documents:
        documentsContent(space)
      }
    }
  }

  private func refreshOverviewCalendar() async {
    calendarAccess = CalendarService.access
    await upcoming.refresh()
    #if DEBUG
    if DebugUIPreview.isRequested("folder-overview-next-meeting") {
      let today = Calendar.current.startOfDay(for: .now)
      let start = Calendar.current.date(byAdding: .hour, value: 13, to: today) ?? today
      let end = Calendar.current.date(byAdding: .hour, value: 14, to: today) ?? start
      let preview = [
        UpcomingMeeting(id: "folder-overview-preview", title: "週次定例 12/24", start: start, end: end)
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

  private func scrollWorkspaceToTop(_ proxy: ScrollViewProxy) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      proxy.scrollTo(WorkspaceScrollTarget.top, anchor: .top)
    }
  }

  @ViewBuilder
  private func filesContent(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
    let isQuerying = CollectionSearch.hasQuery(query)
    let snapshot = folderSearchState.visible(for: request)
    let isPending = isQuerying && snapshot?.isFinal != true
    let localReady = snapshot != nil
    let isSearchingSourceText = isPending && localReady && !model.projectSources.isEmpty
    let children = isQuerying ? [] : model.childFolders(of: space.id)
    let entries = isQuerying
      ? (snapshot?.entries ?? [])
      : model.entries(inFolder: space.id).filter { !isDocument($0) }
    let summaries = model.folderSummaries()

    if isQuerying && isPending && !localReady {
      MemoraSkeleton(rowCount: 2)
        .accessibilityRepresentation { Text("検索中") }
        .frame(maxWidth: .infinity)
        .padding(.top, MemoraSpacing.section)
    } else if isQuerying && entries.isEmpty && !isSearchingSourceText {
      workspaceNoResults
        .padding(.top, MemoraSpacing.section)
    } else if !isQuerying && children.isEmpty && entries.isEmpty {
      workspaceEmpty(.files, actionTitle: "録音する", actionIcon: .waveform) { startRecording() }
    } else {
      ForEach(children) { folder in
        subfolderRow(folder, summary: summaries[folder.id])
      }
      ForEach(entries) { entry in
        entryRow(entry, in: space, isSearching: isQuerying)
      }
      if isSearchingSourceText {
        MemoraLoadingLabel(label: "資料の本文を検索しています…", color: MemoraPalette.textSecondary)
          .font(MemoraTypography.secondary)
          .frame(maxWidth: .infinity)
          .padding(.vertical, MemoraSpacing.sm)
      }
    }
  }

  @ViewBuilder
  private func chatContent(_ space: MemoraSpace) -> some View {
    let isQuerying = CollectionSearch.hasQuery(query)
    let chats = model.projectChats
      .filter { $0.projectID == space.id }
      .filter { !isQuerying || matchesChat($0, query: query) }
      .sorted { $0.updatedAt > $1.updatedAt }

    if isQuerying && chats.isEmpty {
      workspaceNoResults
    } else {
      if !isQuerying {
        folderChatEmptyState(space)
          .padding(.top, MemoraSpacing.xl)
      }
      if !chats.isEmpty {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
          Text("前のチャット")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          Text("\(chats.count)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .memoraCount(chats.count)
          Spacer(minLength: 0)
        }
        .padding(.top, MemoraSpacing.xl)
        .padding(.bottom, MemoraSpacing.sm)
        .memoraEnter()
        ForEach(Array(chats.enumerated()), id: \.element.id) { index, thread in
          ProjectChatRow(thread: thread)
            .contextMenu {
              if canEditProjectChats {
                Button("名前を変更", icon: .pencil) { beginRenamingChat(thread) }
                Button("チャットを削除", icon: .trash, role: .destructive) { beginDeletingChat(thread) }
              }
            }
          if index < chats.count - 1 { MemoraRowDivider() }
        }
      }
    }
  }

  @ViewBuilder
  private func folderChatEmptyState(_ space: MemoraSpace) -> some View {
    let hasDraft = !model.composerDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || model.composerAttachment != nil
    if !hasDraft {
      let suggestions = folderChatSuggestions(for: space)
      FolderChatSuggestionsView(
        suggestions: suggestions,
        scopeNote: space.includesSubfoldersInAI == false
          ? "このフォルダの中だけを見て答えます"
          : "このフォルダとサブフォルダの中を見て答えます"
      ) { suggestion in
        model.composerDraft = suggestion.text
      }
    }
  }

  private func folderChatSuggestions(for space: MemoraSpace) -> [FolderChatSuggestion] {
    let effective = AIEngineService.effectiveEngine(model.askAIConfiguration.engine)
    let cloud = effective == .cloud || effective == .memora
    let counts = model.folderChatScopeCounts(for: space.id, cloud: cloud)
    return FolderChatSuggestions.make(
      meetingCount: counts.meetingCount,
      sourceCount: counts.sourceCount,
      documentCount: counts.documentCount,
      openTaskCount: counts.openTaskCount,
      overdueTaskCount: counts.overdueTaskCount,
      decisionCount: counts.decisionCount,
      openQuestionCount: counts.openQuestionCount
    )
  }

  @ViewBuilder
  private func documentsContent(_ space: MemoraSpace) -> some View {
    let isQuerying = CollectionSearch.hasQuery(query)
    let documents = model.documents
      .filter { document in
        if isQuerying {
          return document.folderIDs.contains { model.folder($0, isInside: space.id) }
            && CollectionSearch.matches(query, fields: [document.displayTitle, document.preview])
        }
        return document.referencesFolder(space.id)
      }
      .sorted { $0.updatedAt > $1.updatedAt }

    if documents.isEmpty {
      if isQuerying { workspaceNoResults }
      else {
        workspaceEmpty(.documents) {
          aiPrompt = ProjectAIPrompt(
            id: "documents",
            question: "このフォルダの記録から資料を作って")
        }
      }
    } else if isSelectionMode {
      ForEach(documents) { document in
        let target = FolderTarget.document(document.id)
        let selected = selectedTargets.contains(target)
        Button {
          toggleSelection(target)
        } label: {
          LibraryFileRow(
            entry: .document(document),
            folderName: isQuerying ? documentSpaceName(document) : nil,
            folderTone: model.tone(forFolder: document.spaceID),
            isSelecting: true,
            isSelected: selected)
        }
        .buttonStyle(.plain)
      }
    } else {
      LazyVGrid(columns: documentColumns, spacing: MemoraSpacing.md) {
        ForEach(documents) { document in
          NavigationLink(value: LibraryRoute.document(document.id)) {
            let card = FolderDocumentCard(
              document: document,
              tone: model.tone(for: space),
              folderName: isQuerying ? documentSpaceName(document) : nil)
            if let zoomNamespace {
              card.memoraZoomSource(id: AnyHashable(document.id), in: zoomNamespace)
            } else {
              card
            }
          }
          .buttonStyle(MemoraRowButtonStyle())
          .navigationLinkIndicatorVisibility(.hidden)
        }
        if !isQuerying {
          Button {
            aiPrompt = ProjectAIPrompt(id: "documents", question: "このフォルダの記録から資料を作って")
          } label: {
            VStack(spacing: MemoraSpacing.sm) {
              MemoraSymbol(width: MemoraBrandTokens.inlineSymbolWidth, variant: .compact)
                .accessibilityHidden(true)
              Text("AIに作ってもらう")
                .font(MemoraTypography.secondary.weight(.medium))
                .foregroundStyle(MemoraPalette.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: 148)
            .memoraCard(fill: MemoraPalette.selection)
            .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          }
          .buttonStyle(MemoraRowButtonStyle())
        }
      }
      .padding(.top, MemoraSpacing.sm)
    }
  }

  private var documentColumns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md, alignment: .top),
          count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  private func subfolderRow(_ folder: MemoraSpace, summary: FolderSummary) -> some View {
    HStack(spacing: 0) {
      NavigationLink(value: LibraryRoute.space(folder.id)) {
        HStack(spacing: MemoraSpacing.md) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(folder.name)
              .font(MemoraTypography.body.weight(.medium))
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(2)
            Text(summary.countSummary)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
        .contentShape(Rectangle())
        .matchedTransitionSourceIfAvailable(id: AnyHashable(folder.id), in: zoomNamespace)
      }
      .buttonStyle(.plain)
      .navigationLinkIndicatorVisibility(.hidden)
      .padding(.vertical, MemoraSpacing.xs)

      if !typeSize.isAccessibilitySize {
        Menu {
          Button("開く", icon: .folder) { model.push(.space(folder.id)) }
          Button("サブフォルダを作成", icon: .folderBadgePlus) {
            subfolderCreationParent = folder
          }
          .disabled(model.folderDepth(folder.id) >= MemoraModel.maximumFolderDepth)
          Button("名前を変更", icon: .pencil) { renameFolderTarget = folder }
          Button("移動", icon: .arrowUpRightSquare) { moveFolderTarget = folder }
          let siblings = model.childFolders(of: folder.parentFolderID)
          let group = FolderSorting.manualGroup(for: folder, in: siblings)
          if let index = group.firstIndex(where: { $0.id == folder.id }) {
            Button("上へ移動", icon: .chevronUp) { model.moveFolderOrder(folder.id, offset: -1) }
              .disabled(index == 0)
            Button("下へ移動", icon: .chevronDown) { model.moveFolderOrder(folder.id, offset: 1) }
              .disabled(index == group.count - 1)
          }
          Divider()
          Button("削除", icon: .trash, role: .destructive) { model.deleteFolder(folder.id) }
        } label: {
          Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .accessibilityHidden(true)
        }
        .accessibilityLabel("\(folder.name)の操作")
        .tint(MemoraPalette.textPrimary)
      }
    }
  }

  private func entryRow(_ entry: LibraryEntry, in space: MemoraSpace, isSearching: Bool) -> some View {
    let target = folderTarget(for: entry)
    let selected = target.map { selectedTargets.contains($0) } ?? false
    let meetingID: UUID? = if case .meeting(let meeting) = entry { meeting.id } else { nil }
    let leadingAction: MemoraSwipeAction? = {
      guard let meetingID, !isSelectionMode else { return nil }
      return MemoraSwipeAction(title: "選ぶ", icon: .checkmarkCircle) {
        beginSelectionMode(with: .meeting(meetingID))
      }
    }()
    let trailingAction: MemoraSwipeAction? = {
      guard let meetingID, !isSelectionMode else { return nil }
      return MemoraSwipeAction(title: "削除", icon: .trash, kind: .destructive) {
        model.deleteMeeting(meetingID)
      }
    }()
    @ViewBuilder func card() -> some View {
      let content = LibraryFileRow(
        entry: entry,
        folderName: isSearching ? entryFolderName(entry) : nil,
        folderTone: model.tone(forFolder: entry.folderIDs.first),
        isSelecting: isSelectionMode,
        isSelected: selected,
        onSelect: {
          if isSelectionMode {
            if let target { toggleSelection(target) }
          } else if let target {
            beginSelectionMode(with: target)
          }
        })
      if let zoomNamespace {
        content.memoraZoomSource(id: entry.transitionID, in: zoomNamespace,
                                 surface: isSelectionMode && selected
                                   ? MemoraPalette.selection : MemoraPalette.background)
      } else {
        content
      }
    }
    func openEntry() {
      if isSelectionMode {
        if let target { toggleSelection(target) }
      } else {
        InteractionFeedback.shared.send(.tap)
        model.push(entry.route)
      }
    }
    return MemoraSwipeRow(id: entry.id, openID: $openSwipeRow,
                          leading: leadingAction, trailing: trailingAction) {
      card()
        .contentShape(Rectangle())
        .onTapGesture { openEntry() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openEntry() }
        .contextMenu {
          if isSelectionMode {
            Button(selected ? "選択を解除" : "選択", icon: .checkmarkCircle) {
              if let target { toggleSelection(target) }
            }
          } else {
            Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
            if let target {
              Button("フォルダに追加", icon: .folder) { moveEntryTarget = target }
              Button("フォルダへ移動", icon: .arrowUpRightSquare) { relocateEntryTarget = target }
              Button("フォルダから外す", icon: .tray) {
                if target.remove(from: space.id, in: model) { }
              }
            }
            if case .meeting(let meeting) = entry {
              Button("選ぶ", icon: .checkmarkCircle) { beginSelectionMode(with: .meeting(meeting.id)) }
              Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
              Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
            }
          }
        }
    }
  }

  private func workspaceEmpty(_ tab: ProjectWorkspaceTab,
                              actionTitle: LocalizedStringKey? = nil,
                              actionIcon: MemoraIcon? = nil,
                              action: @escaping () -> Void) -> some View {
    MemoraEmptyState(
      illustration: .folder,
      title: tab.emptyTitle,
      message: tab.emptyDescription,
      actionTitle: actionTitle ?? tab.emptyActionTitle,
      actionIcon: actionIcon ?? tab.emptyActionIcon,
      action: action
    )
    .padding(.top, MemoraSpacing.section)
    .padding(.bottom, MemoraSpacing.lg)
  }

  private var workspaceNoResults: some View {
    CollectionSearchState(
      title: "見つかりませんでした",
      message: "別の語句を入力してください。",
      clear: { query = "" },
      clearTitle: "検索をやり直す",
      isEmbedded: true
    )
  }

  // MARK: - Search helpers

  private var searchPrompt: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダを検索"
    case .chat: "チャット名を検索"
    case .documents: "成果物を検索"
    }
  }

  private var searchScopeTitle: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダを検索"
    case .chat: "チャットを検索"
    case .documents: "成果物を検索"
    }
  }

  private var searchScopeMessage: String {
    switch selectedTab {
    case .overview, .files, .sources, .images: "このフォルダとサブフォルダのノート・資料のタイトルと本文から探せます。"
    case .chat: "チャット名と最後のメッセージから探せます。"
    case .documents: "成果物のタイトルと短いプレビューから探せます。"
    }
  }

  private func matchesChat(_ thread: ProjectChatThread, query: String) -> Bool {
    CollectionSearch.matches(query, fields: [thread.title, chatPreview(thread)])
  }

  private func chatPreview(_ thread: ProjectChatThread) -> String {
    if let text = thread.messages.last?.text.trimmingCharacters(in: .whitespacesAndNewlines),
       !text.isEmpty {
      return String(text.replacingOccurrences(of: "\n", with: " ").prefix(120))
    }
    return "まだメッセージはありません"
  }

  private func isDocument(_ entry: LibraryEntry) -> Bool {
    if case .document = entry { return true }
    return false
  }

  private func folderTarget(for entry: LibraryEntry) -> FolderTarget? {
    switch entry {
    case .meeting(let meeting): .meeting(meeting.id)
    case .document(let document): .document(document.id)
    case .source(let source): .source(source.id)
    }
  }

  private var folderSearchRequest: FolderSearchRequest {
    let source = model.sourceSearchRequest(for: query)
    return FolderSearchRequest(query: query, sourceRequest: source,
      revision: model.collectionSearchRevision, mediaRevision: model.mediaSearchRevision,
      folderID: spaceID)
  }

  private func isCurrentFolderSearch(_ request: FolderSearchRequest) -> Bool {
    !Task.isCancelled
      && folderSearchRequest == request
      && model.sourceSearchRequest(for: request.query) == request.sourceRequest
      && model.collectionSearchRevision == request.revision
      && model.mediaSearchRevision == request.mediaRevision
      && model.space(id: request.folderID) != nil
  }

  @MainActor
  private func runFolderSearch(_ request: FolderSearchRequest) async {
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

  private func entryFolderName(_ entry: LibraryEntry) -> String? {
    guard let id = entry.folderIDs.first, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  private func documentSpaceName(_ document: MemoraDocument) -> String? {
    guard let id = document.spaceID, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  // MARK: - Selection

  private func beginSelectionMode(with target: FolderTarget? = nil) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      selectedTab = .files
      isSelectionMode = true
      selectedTargets = target.map { [$0] } ?? []
      model.isFileSelectionActive = true
    }
  }

  private func toggleSelection(_ target: FolderTarget) {
    InteractionFeedback.shared.send(.selection)
    if selectedTargets.contains(target) { selectedTargets.remove(target) }
    else { selectedTargets.insert(target) }
  }

  private func endSelection() {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isSelectionMode = false
      selectedTargets = []
      model.isFileSelectionActive = false
    }
  }

  private var selectedMeetingIDs: Set<UUID> {
    Set(selectedTargets.compactMap { target in
      if case .meeting(let id) = target { return id }
      return nil
    })
  }

  private var allSelectedAreNotes: Bool {
    !selectedTargets.isEmpty && selectedTargets.allSatisfy { target in
      if case .meeting = target { return true }
      return false
    }
  }

  private var selectionBar: some View {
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

  private func selectionAction(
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

  private func applyBulk(_ action: BulkFolderAction, destination: UUID?) {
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

  private var canEditFolder: Bool {
    model.currentTeamID == nil && !model.isStoreProtected && !model.isRestoring
  }

  private var canEditProjectChats: Bool { canEditFolder }

  private var parentPath: String? {
    let path = model.folderPath(spaceID).dropLast()
    guard !path.isEmpty else { return nil }
    return path.map(\.name).joined(separator: " / ")
  }

  /// This folder detail is the visible Library destination.
  private var isTopWorkspaceRoute: Bool {
    model.selectedTab == .library && model.libraryPath.last == .space(spaceID)
  }

  private func startRecording() {
    guard let context = LocalImportContext(projectID: spaceID, in: model) else { return }
    Task { await model.startCapture(spaceID: spaceID, context: context) }
  }

  private func syncWorkspaceTab() {
    model.activeFolderWorkspaceID = spaceID
    model.activeFolderWorkspaceTab = selectedTab
  }

  private func createPage() {
    guard let page = model.createPage(projectID: spaceID) else {
      pageCreationFailed = true
      return
    }
    createdPage = page
  }

  private func beginRenamingChat(_ thread: ProjectChatThread) {
    guard canEditProjectChats, model.space(id: spaceID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == spaceID else { return }
    renamingChat = current
  }

  private func beginDeletingChat(_ thread: ProjectChatThread) {
    guard canEditProjectChats, model.space(id: spaceID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == spaceID else { return }
    chatPendingDeletion = current
    isChatDeletionPresented = true
  }

  private func deletePendingChat(in projectID: UUID) {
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
  private func endWorkspaceSearchWhenLeavingRoute(from previous: [LibraryRoute],
                                                  to current: [LibraryRoute]) {
    guard previous.last == .space(spaceID), current.last != .space(spaceID) else { return }
    endWorkspaceSearchWhenLeaving()
  }

  private func endWorkspaceSearchWhenLeaving() {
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
private enum WorkspaceScrollTarget: Hashable {
  case top
}

/// One question the folder hands to Ask AI, fixed before the sheet opens.
private struct ProjectAIPrompt: Identifiable {
  var id: String
  var question: String
}
