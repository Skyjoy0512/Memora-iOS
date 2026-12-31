import SwiftUI

/// The Library is a folder browser. It lists folders, the ways to look across
/// them, and — while searching — the files themselves. The meetings list lives
/// on Home, so the two surfaces never duplicate each other.
struct LibraryView: View {
  @Environment(MemoraModel.self) var model
  @Environment(\.dynamicTypeSize) var typeSize
  @Environment(\.scenePhase) var scenePhase
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @Namespace var zoomNamespace
  @State var query = ""
  @State var isSearching = false
  @State var kindFilter = LibraryKindFilter.all
  @State var dateFilter = LibraryDateFilter.all
  @AppStorage(MemoraModel.StorageKey.folderDisplayMode) var folderDisplayModeRaw = FolderDisplayMode.grid.rawValue
  @AppStorage(MemoraModel.StorageKey.folderSortField) var folderSortFieldRaw = FolderSortField.updated.rawValue
  @AppStorage(MemoraModel.StorageKey.folderSortAscending) var folderSortAscending = false
  @State var browserWidth: CGFloat = 0
  @State var isFolderCreationPresented = false
  @State var folderCreationParentID: UUID?
  @State var renameTarget: MemoraSpace?
  @State var moveTarget: MemoraSpace?
  @State var deleteTarget: MemoraSpace?
  @State var moveEntryTarget: FolderTarget?
  @State var relocateEntryTarget: FolderTarget?
  @State var shareTarget: Meeting?
  @State var searchState = SearchResultState<LibrarySearchRequest, LibraryEntry>()
  @State var pageEditTarget: MemoraDocument?
  @State var pageCreationFailed = false
  @State var isReadingPhotoText = false
  @State var isFolderSelectionMode = false
  @State var selectedFolderIDs: Set<UUID> = []
  @State var isBulkMovePresented = false
  @State var isBulkDeletePresented = false
  @State var folderSelectionFailure = false
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model
    let request = searchRequest

    NavigationStack(path: $model.libraryPath) {
      ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Group {
            if isSearching && !CollectionSearch.hasQuery(query) {
              CollectionSearchState(
                title: "ライブラリを検索",
                message: "フォルダ名、ノートのタイトルと本文、資料、成果物から探せます。",
                isEmbedded: true
              )
              .padding(.top, MemoraSpacing.lg)
            } else if CollectionSearch.hasQuery(query) {
              searchResults(request)
            } else {
              folderBrowser
            }
          }
          .id("library.top")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { proxy in
          proxy.size.width
        } action: { width in
          if abs(browserWidth - width) > 0.5 { browserWidth = width }
        }
        .animation(reduceMotion ? nil : MemoraMotion.control, value: folderDisplayModeRaw)
        .padding(.horizontal, ProjectLayout.horizontalInset)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, model.bottomContentClearance)
      }
      .scrollDismissesKeyboard(.immediately)
      .tracksRootTabScroll()
      .memoraTabContent(isSelected: model.selectedTab == .library)
      .background(MemoraPalette.background)
      .navigationTitle(isFolderSelectionMode ? "\(selectedFolderIDs.count)件を選択" : "ライブラリ")
      .memoraCenteredInlineTitle()
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ライブラリを検索", selection: nil)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          if isFolderSelectionMode {
            ToolbarIconButton("選択を終了", icon: .xmark) { endFolderSelection() }
          } else {
            ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
          }
        }
        if !typeSize.isAccessibilitySize, !isFolderSelectionMode {
          ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
            ToolbarIconButton("ライブラリを検索", icon: .magnifyingglass) { isSearching = true }
          }
        }
        if !isFolderSelectionMode {
          ToolbarMenuActionItem {
            libraryOptionsMenu
          }
        }
      }
      .task(id: request) {
        await runSearch(request)
      }
      .task(id: photoSearchGeneration, priority: .utility) { [generation = photoSearchGeneration] in
        guard !Task.isCancelled else { return }
        isReadingPhotoText = false
        guard let generation else { return }
        isReadingPhotoText = true
        await model.preparePhotoSearchIndex()
        if !Task.isCancelled, photoSearchGeneration == generation { isReadingPhotoText = false }
      }
      .navigationDestination(for: LibraryRoute.self) { route in
        destinationView(route)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if isFolderSelectionMode { folderSelectionBar }
      }
      .sheet(isPresented: $isFolderCreationPresented) {
        FolderCreationSheet(parentID: folderCreationParentID) { id in
          model.push(.space(id))
        }
      }
      .sheet(isPresented: $isBulkMovePresented) {
        FolderBulkMoveSheet(folderIDs: selectedFolderIDs) { destination in
          let moved = model.moveFolders(selectedFolderIDs, to: destination)
          if moved { endFolderSelection() }
          return moved
        }
      }
      .alert("フォルダを削除できませんでした", isPresented: $folderSelectionFailure) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存できなかったため、フォルダとファイルの所属は変更していません。空き容量と保存先を確認して、もう一度お試しください。")
      }
      .sheet(item: $renameTarget) { folder in
        RenameSpaceSheet(space: folder)
      }
      .sheet(item: $moveTarget) { folder in
        MoveFolderSheet(folder: folder)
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
      .sheet(item: $pageEditTarget) { page in
        DocumentEditSheet(document: page)
      }
      .alert("ページを作成できませんでした", isPresented: $pageCreationFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
      .onChange(of: model.selectedTab) { _, tab in
        guard tab != .library else { return }
        isSearching = false
        endFolderSelection()
      }
      .onChange(of: model.libraryPath) { _, _ in
        if isFolderSelectionMode { endFolderSelection() }
      }
      .onChange(of: model.isFileSelectionActive) { _, active in
        if !active, isFolderSelectionMode {
          isFolderSelectionMode = false
          selectedFolderIDs = []
        }
      }
      .onDisappear { endFolderSelection() }
      .onChange(of: model.sidebarSearchRequest) { _, request in
        guard request != nil, model.selectedTab == .library, !model.isToolsPresented,
              model.libraryPath.isEmpty else { return }
        isSearching = true
      }
      .task {
        await model.cloudSharing.refreshIfConfirmed()
      }
      .onChange(of: scenePhase) { _, phase in
        guard phase == .active else { return }
        Task { await model.cloudSharing.refreshIfConfirmed() }
      }
      .refreshable {
        await model.refresh()
        await model.cloudSharing.refreshIfConfirmed()
      }
      .onChange(of: model.tabReselectRequest) { _, request in
        guard request?.tab == .library else { return }
        if isSearching {
          isSearching = false
          query = ""
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
          proxy.scrollTo("library.top", anchor: .top)
        }
      }
      }
    }
    .memoraScreenEntrance()
  }

}

/// The kinds the Library can narrow its search results to. The same enum is
/// used by folder screens, so a filter means the same thing everywhere.
enum LibraryKindFilter: String, CaseIterable, Identifiable {
  case all
  case minutes
  case documents
  case sources

  var id: Self { self }

  var title: String {
    switch self {
    case .all: "すべて"
    case .minutes: "ノート"
    case .documents: "成果物"
    case .sources: "資料"
    }
  }

  static let displayOrder: [LibraryKindFilter] = [.all, .minutes, .sources, .documents]

  func includes(_ entry: LibraryEntry) -> Bool {
    switch entry {
    case .meeting: includes(.meeting)
    case .source: includes(.source)
    case .document: includes(.document)
    }
  }

  func includes(_ kind: LibraryEntryRef.Kind) -> Bool {
    switch self {
    case .all: true
    case .minutes: kind == .meeting
    case .documents: kind == .document
    case .sources: kind == .source
    }
  }
}
