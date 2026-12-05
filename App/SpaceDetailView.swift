import SwiftUI

struct SpaceDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var spaceID: UUID
  var zoomNamespace: Namespace.ID?
  @State private var selectedTab = ProjectWorkspaceTab.sources
  @State private var aiPrompt: ProjectAIPrompt?
  @State private var isRenaming = false
  @State private var isDeleting = false
  @State private var query = ""
  @State private var isSearching = false
  @State private var ownsWorkspaceSearch = false
  @State private var renamingChat: ProjectChatThread?
  @State private var chatPendingDeletion: ProjectChatThread?
  @State private var isChatDeletionPresented = false
  @State private var isImportingAIHistory = false
  @State private var isAddingFiles = false
  @State private var createdPage: MemoraDocument?
  @State private var pageCreationFailed = false

  var body: some View {
    if let space = model.space(id: spaceID) {
      let content = workspaceCollections()

      VStack(spacing: 0) {
        MemoraSectionPicker(items: ProjectWorkspaceTab.visibleOrder, selection: $selectedTab, title: \.title, compact: true)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.vertical, MemoraSpacing.sm)
          .accessibilityIdentifier("project.workspace.sections")
        workspaceContent(content)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .animation(reduceMotion ? nil : MemoraMotion.control, value: selectedTab)
      .background(MemoraPalette.background)
      .onAppear { model.noteProjectUsed(space.id) }
      .navigationTitle(space.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if selectedTab == .sources {
          ToolbarActionItem(usesSystemBackground: true) {
            ToolbarIconButton("参考資料を追加", icon: .paperclip) {
              model.sourceAddProjectID = spaceID
            }
            .accessibilityHint("このプロジェクトに保存します")
          }
        }
        if selectedTab == .documents {
          ToolbarActionItem(usesSystemBackground: true) {
            ToolbarIconButton("新しいページ", icon: .squareAndPencil) {
              createPage()
            }
            .disabled(!canCreatePage)
            .accessibilityHint("このプロジェクトに保存します")
          }
        }
        ToolbarActionItem(usesSystemBackground: true) {
          ToolbarIconButton("検索", icon: .magnifyingglass) { isSearching = true }
            .accessibilityHint(Text(searchPrompt))
        }
        ToolbarActionItem(usesSystemBackground: true) {
          Menu {
            Button("新しいチャット", icon: .squareAndPencil) {
              if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
            }
            .disabled(model.isRestoring || model.isStoreProtected)
            if canEditProjectChats {
              Button("Ask AIの履歴から追加", icon: .clockArrowCirclepath) {
                isImportingAIHistory = true
              }
            }
            Button("既存記録を移動", icon: .folder) { isAddingFiles = true }
            Button("AIに資料を作ってもらう", icon: .sparkles) {
              aiPrompt = ProjectAIPrompt(
                id: "documents",
                question: "このプロジェクトの記録から資料を作って")
            }
            Button("未決事項を質問", icon: .sparkles) {
              aiPrompt = ProjectAIPrompt(
                id: "open-questions",
                question: "このプロジェクトでまだ決まっていないことは？")
            }
            NavigationLink("関連タスク", value: LibraryRoute.projectTasks(spaceID))
            Button("チームで共有", icon: .personBadgePlus) {
              Task { await model.shareSpaceWithTeam(space.id) }
            }
            Divider()
            Button("名前を変更", icon: .pencil) { isRenaming = true }
            Button("削除", icon: .trash, role: .destructive) { isDeleting = true }
          } label: {
            ToolbarActionLabel("その他", icon: .ellipsis)
          }
        }
      }
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: searchPrompt)
      .sheet(isPresented: $isAddingFiles) { ProjectFilePickerSheet(spaceID: spaceID) }
      .sheet(isPresented: $isImportingAIHistory) { AIHistoryImportSheet(spaceID: spaceID) }
      .interactionFeedback(.tap, trigger: isAddingFiles) { _, presented in presented }
      .sheet(item: $createdPage) { page in
        DocumentEditSheet(document: page)
      }
      .sheet(item: $aiPrompt) { prompt in
        AIQuestionView(scope: .space(space.id), askingQuestion: prompt.question)
      }
      .sheet(isPresented: $isRenaming) { RenameSpaceSheet(space: space) }
      .sheet(item: $renamingChat) { thread in
        ProjectChatRenameSheet(thread: thread)
      }
      .alert("ページを保存できませんでした", isPresented: $pageCreationFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
      .confirmationDialog("このチャットを削除しますか？", isPresented: $isChatDeletionPresented, titleVisibility: .visible) {
        Button("削除", role: .destructive) { deletePendingChat(in: spaceID) }
        Button("キャンセル", role: .cancel) { chatPendingDeletion = nil }
      } message: {
        Text("会話だけを削除します。ソースやプロジェクトは削除しません。")
      }
      .confirmationDialog("このプロジェクトを削除しますか？", isPresented: $isDeleting, titleVisibility: .visible) {
        Button("削除", role: .destructive) {
          if model.deleteSpace(space.id) { dismiss() }
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("録音・資料・ソースとチャットは削除せず、所属を解除します。")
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
      .onChange(of: model.libraryPath) { previousPath, currentPath in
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
      // A chat row pushes its own destination rather than a value route, so
      // disappearance is the only signal that this detail is no longer on top.
      .onDisappear { endWorkspaceSearchWhenLeaving() }
    } else {
      ContentUnavailableView("プロジェクトが見つかりません", icon: .folderBadgeQuestionmark)
    }
  }

  /// The filtered collections this workspace renders, derived once per redraw.
  private func workspaceCollections() -> WorkspaceCollection {
    let isFiltering = isSearching && CollectionSearch.hasQuery(query)
    return WorkspaceCollection(
      chats: model.projectChats
        .filter { $0.projectID == spaceID }
        .filter { !isFiltering || matchesChat($0, query: query) }
        .sorted { $0.updatedAt > $1.updatedAt },
      files: model.workspaceFiles(projectID: spaceID)
        .filter { if case .recording = $0 { true } else { false } }
        .filter { !isFiltering || matchesWorkspaceItem($0, query: query) },
      documents: model.documents
        .filter { $0.spaceID == spaceID }
        .filter { !isFiltering || matchesDocument($0, query: query) }
        .sorted { $0.updatedAt > $1.updatedAt },
      sources: model.workspaceSources(projectID: spaceID)
        .filter { !isFiltering || matchesWorkspaceItem($0, query: query) },
      photos: model.projectPhotos(projectID: spaceID)
        .filter { !isFiltering || CollectionSearch.matches(query, fields: [$0.recordTitle]) }
    )
  }

  /// The selected tab's content. Search replaces the collection, and a search
  /// with no query explains its scope rather than showing the list behind it.
  @ViewBuilder
  private func workspaceContent(_ content: WorkspaceCollection) -> some View {
    let chats = content.chats
    let files = content.files
    let documents = content.documents
    let sources = content.sources
    let photos = content.photos
    if isSearching && !CollectionSearch.hasQuery(query) {
      workspaceSearchState(title: searchScopeTitle, message: searchScopeMessage)
    } else {
      switch selectedTab {
      case .chat:
        if chats.isEmpty {
          if isSearching {
            workspaceNoResults
          } else {
            workspaceEmpty(.chat) {
              if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
            }
          }
        } else {
          workspaceScroll {
            ForEach(chats) { thread in
              workspaceChatRow(thread, in: spaceID)
            }
          }
        }
      case .documents:
        if documents.isEmpty {
          if isSearching {
            workspaceNoResults
          } else {
            workspaceEmpty(.documents, actionTitle: "新しいページ", actionIcon: .squareAndPencil) {
              createPage()
            }
          }
        } else {
          workspaceScroll {
            ForEach(documents) { document in
              ProjectWorkspaceRow(item: .document(document), zoomNamespace: zoomNamespace)
                .padding(.vertical, MemoraSpacing.sm)
            }
          }
        }
      case .sources, .files, .images:
        if isSearching && files.isEmpty && sources.isEmpty && photos.isEmpty {
          workspaceNoResults
        } else {
          workspaceScroll {
            if !isSearching || !files.isEmpty {
              workspaceSectionHeader("記録", count: files.count)
                .id("project.workspace.records")
              if files.isEmpty {
                workspaceEmptyContent(.files) {
                  Task { await model.startCapture(spaceID: spaceID) }
                }
              } else {
                ForEach(files) { item in
                  ProjectWorkspaceRow(item: item, zoomNamespace: zoomNamespace)
                    .padding(.vertical, MemoraSpacing.sm)
                    .id(item.id)
                }
              }
            }
            if !isSearching || !sources.isEmpty {
              workspaceSectionHeader("参考資料", count: sources.count)
                .id("project.workspace.sources")
              if sources.isEmpty {
                workspaceEmptyContent(.sources) { model.sourceAddProjectID = spaceID }
              } else {
                ForEach(sources) { item in
                  ProjectWorkspaceRow(item: item, zoomNamespace: zoomNamespace)
                    .padding(.vertical, MemoraSpacing.sm)
                    .id(item.id)
                }
              }
            }
            if !photos.isEmpty {
              DisclosureGroup {
                ProjectPhotoGrid(photos: photos)
                  .padding(.vertical, MemoraSpacing.sm)
              } label: {
                workspaceSectionHeader("写真", count: photos.count)
              }
              .id("project.workspace.photos")
              .accessibilityIdentifier("project.workspace.photos")
              .transaction { transaction in
                if reduceMotion { transaction.disablesAnimations = true }
              }
            }
          }
        }
      }
    }
  }

  private func workspaceChatRow(_ thread: ProjectChatThread, in projectID: UUID) -> some View {
    ProjectChatRow(thread: thread)
      .padding(.vertical, MemoraSpacing.sm)
      .contextMenu {
        if canEditProjectChats {
          Button("名前を変更", icon: .pencil) {
            beginRenamingChat(thread, in: projectID)
          }
          Button("チャットを削除", icon: .trash, role: .destructive) {
            beginDeletingChat(thread, in: projectID)
          }
        }
      }
  }

  /// One scrolling surface per section, with the same reading width as the composer.
  private func workspaceScroll<Rows: View>(@ViewBuilder rows: () -> Rows) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        rows()
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .scrollIndicators(.visible)
  }

  /// One section heading inside the consolidated Sources tab.
  private func workspaceSectionHeader(_ title: LocalizedStringKey, count: Int) -> some View {
    ProjectSectionHeader(title, count: count) { EmptyView() }
      .padding(.top, MemoraSpacing.md)
      .padding(.bottom, MemoraSpacing.xs)
  }

  /// The shared empty state without a nested scroll view, for sections that
  /// share the Sources scroll surface.
  private func workspaceEmptyContent(_ tab: ProjectWorkspaceTab,
                                     actionTitle: LocalizedStringKey? = nil,
                                     actionIcon: MemoraIcon? = nil,
                                     action: @escaping () -> Void) -> some View {
    MemoraEmptyState(
      icon: tab.emptyIcon,
      title: tab.emptyTitle,
      message: tab.emptyDescription,
      actionTitle: actionTitle ?? tab.emptyActionTitle,
      actionIcon: actionIcon ?? tab.emptyActionIcon,
      action: action
    )
  }

  private func workspaceEmpty(_ tab: ProjectWorkspaceTab,
                              actionTitle: LocalizedStringKey? = nil,
                              actionIcon: MemoraIcon? = nil,
                              action: @escaping () -> Void) -> some View {
    ScrollView {
      workspaceEmptyContent(tab, actionTitle: actionTitle, actionIcon: actionIcon, action: action)
        .padding(.top, MemoraSpacing.section)
        .padding(.bottom, model.bottomContentClearance)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  /// Search guidance stays above the keyboard and replaces the collection.
  private func workspaceSearchState(title: String, message: String,
                                    clear: (() -> Void)? = nil) -> some View {
    CollectionSearchState(title: title, message: message, clear: clear,
      clearTitle: "検索をやり直す")
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(MemoraPalette.background)
  }

  private var workspaceNoResults: some View {
    workspaceSearchState(title: "見つかりませんでした",
      message: "別の語句を入力してください。", clear: { query = "" })
  }

  private var searchPrompt: String {
    switch selectedTab {
    case .chat: "チャット名を検索"
    case .documents: "資料名を検索"
    case .sources, .files, .images: "記録・参考資料を検索"
    }
  }

  private var searchScopeTitle: String {
    switch selectedTab {
    case .chat: "チャットを検索"
    case .documents: "資料を検索"
    case .sources, .files, .images: "記録と参考資料を検索"
    }
  }

  private var searchScopeMessage: String {
    switch selectedTab {
    case .chat: "チャット名と最後のメッセージから探せます。"
    case .documents: "資料名と短いプレビューから探せます。"
    case .sources, .files, .images: "記録と参考資料のタイトル、短いプレビューから探せます。"
    }
  }

  private func matchesChat(_ thread: ProjectChatThread, query: String) -> Bool {
    CollectionSearch.matches(query, fields: [thread.title, chatPreview(thread)])
  }

  /// The same bounded preview the row shows, not a separate body index.
  private func chatPreview(_ thread: ProjectChatThread) -> String {
    if let text = thread.messages.last?.text.trimmingCharacters(in: .whitespacesAndNewlines),
       !text.isEmpty {
      return String(text.replacingOccurrences(of: "\n", with: " ").prefix(120))
    }
    return thread.projectID == nil ? "保管した会話" : "まだメッセージはありません"
  }

  private func matchesWorkspaceItem(_ item: ProjectWorkspaceItem, query: String) -> Bool {
    switch item {
    case .source(let source):
      return CollectionSearch.matches(query, fields: [source.title])
    case .recording(let meeting):
      return CollectionSearch.matches(query, fields: [meeting.displayTitle, meeting.shortSummaryPreview])
    case .document(let document):
      return matchesDocument(document, query: query)
    }
  }

  private func matchesDocument(_ document: MemoraDocument, query: String) -> Bool {
    CollectionSearch.matches(query, fields: [document.displayTitle, document.preview])
  }

  /// This Workspace detail is the visible Library destination.
  private var isTopWorkspaceRoute: Bool {
    model.selectedTab == .library && model.libraryPath.last == .space(spaceID)
  }

  /// A search field belongs to the route that opened it. Leaving through a
  /// value route closes only this view's search, so the source or chat detail
  /// that was pushed still gets its own Ask AI composer.
  private func endWorkspaceSearchWhenLeavingRoute(from previous: [LibraryRoute],
                                                  to current: [LibraryRoute]) {
    guard previous.last == .space(spaceID), current.last != .space(spaceID) else { return }
    endWorkspaceSearchWhenLeaving()
  }

  /// The chat row pushes its own destination rather than a value route, so a
  /// disappearance is also a genuine leave. The owner flag means only the
  /// search this Workspace opened is reset, never a detail's own search.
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

  private var canEditProjectChats: Bool {
    model.currentTeamID == nil && !model.isStoreProtected && !model.isRestoring
  }

  private func beginRenamingChat(_ thread: ProjectChatThread, in projectID: UUID) {
    guard canEditProjectChats, model.space(id: projectID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == projectID else { return }
    renamingChat = current
  }

  private func beginDeletingChat(_ thread: ProjectChatThread, in projectID: UUID) {
    guard canEditProjectChats, model.space(id: projectID) != nil,
          let current = model.projectChat(id: thread.id),
          current.projectID == projectID else { return }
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

  private var canCreatePage: Bool {
    model.currentTeamID == nil && !model.isStoreProtected
  }

  private func createPage() {
    guard let page = model.createPage(projectID: spaceID) else {
      pageCreationFailed = true
      return
    }
    createdPage = page
  }

}

/// One question the workspace hands to Ask AI, fixed before the sheet opens.
private struct ProjectAIPrompt: Identifiable {
  var id: String
  var question: String
}

/// The workspace's filtered collections, so the body derives search results
/// once and every tab renders the same real values.
private struct WorkspaceCollection {
  var chats: [ProjectChatThread]
  var files: [ProjectWorkspaceItem]
  var documents: [MemoraDocument]
  var sources: [ProjectWorkspaceItem]
  var photos: [ProjectPhoto]
}
