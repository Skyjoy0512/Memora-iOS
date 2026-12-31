import SwiftUI

extension SpaceDetailView {
  // MARK: - Toolbar

  @ToolbarContentBuilder
  func toolbar(_ space: MemoraSpace) -> some ToolbarContent {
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

  func workspaceScroll(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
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
  var folderOverview: FolderOverview {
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
  func workspaceIntro(_ space: MemoraSpace) -> some View {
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
  func workspaceBody(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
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

  func refreshOverviewCalendar() async {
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

  func scrollWorkspaceToTop(_ proxy: ScrollViewProxy) {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      proxy.scrollTo(WorkspaceScrollTarget.top, anchor: .top)
    }
  }

  @ViewBuilder
  func filesContent(_ space: MemoraSpace, request: FolderSearchRequest) -> some View {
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
  func chatContent(_ space: MemoraSpace) -> some View {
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
  func folderChatEmptyState(_ space: MemoraSpace) -> some View {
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

  func folderChatSuggestions(for space: MemoraSpace) -> [FolderChatSuggestion] {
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
  func documentsContent(_ space: MemoraSpace) -> some View {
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

  var documentColumns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md, alignment: .top),
          count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  func subfolderRow(_ folder: MemoraSpace, summary: FolderSummary) -> some View {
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

  func entryRow(_ entry: LibraryEntry, in space: MemoraSpace, isSearching: Bool) -> some View {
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

  func workspaceEmpty(_ tab: ProjectWorkspaceTab,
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

  var workspaceNoResults: some View {
    CollectionSearchState(
      title: "見つかりませんでした",
      message: "別の語句を入力してください。",
      clear: { query = "" },
      clearTitle: "検索をやり直す",
      isEmbedded: true
    )
  }
}
