import SwiftUI

/// The Library is a folder browser. It lists folders, the ways to look across
/// them, and — while searching — the files themselves. The meetings list lives
/// on Home, so the two surfaces never duplicate each other.
struct LibraryView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var zoomNamespace
  @State private var query = ""
  @State private var isSearching = false
  @State private var kindFilter = LibraryKindFilter.all
  @State private var dateFilter = LibraryDateFilter.all
  @AppStorage(MemoraModel.StorageKey.folderDisplayMode) private var folderDisplayModeRaw = FolderDisplayMode.grid.rawValue
  @AppStorage(MemoraModel.StorageKey.folderSortField) private var folderSortFieldRaw = FolderSortField.updated.rawValue
  @AppStorage(MemoraModel.StorageKey.folderSortAscending) private var folderSortAscending = false
  @State private var browserWidth: CGFloat = 0
  @State private var isFolderCreationPresented = false
  @State private var folderCreationParentID: UUID?
  @State private var renameTarget: MemoraSpace?
  @State private var moveTarget: MemoraSpace?
  @State private var deleteTarget: MemoraSpace?
  @State private var moveEntryTarget: FolderTarget?
  @State private var relocateEntryTarget: FolderTarget?
  @State private var shareTarget: Meeting?
  @State private var searchState = SearchResultState<LibrarySearchRequest, LibraryEntry>()
  @State private var pageEditTarget: MemoraDocument?
  @State private var pageCreationFailed = false
  @State private var isReadingPhotoText = false
  @State private var isFolderSelectionMode = false
  @State private var selectedFolderIDs: Set<UUID> = []
  @State private var isBulkMovePresented = false
  @State private var isBulkDeletePresented = false
  @State private var folderSelectionFailure = false
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model
    let request = searchRequest

    NavigationStack(path: $model.libraryPath) {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.md) {
          if isSearching && !CollectionSearch.hasQuery(query) {
            CollectionSearchState(
              title: "ライブラリを検索",
              message: "フォルダ名、議事録のタイトルと本文、資料、成果物から探せます。",
              isEmbedded: true
            )
            .padding(.top, MemoraSpacing.lg)
          } else if CollectionSearch.hasQuery(query) {
            searchResults(request)
          } else {
            folderBrowser
          }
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
      .toolbarBackground(MemoraPalette.background, for: .navigationBar)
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
      .confirmationDialog("選択したフォルダを削除しますか？", isPresented: $isBulkDeletePresented,
                          titleVisibility: .visible) {
        Button("削除", role: .destructive) { deleteSelectedFolders() }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("選択した\(selectedFolderIDs.count)件のフォルダを削除します。中の議事録・資料・成果物・チャットは削除しません。ファイルは上の階層へ、一番上なら未分類へ移ります。")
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
      .confirmationDialog(
        "このフォルダを削除しますか？",
        isPresented: Binding(
          get: { deleteTarget != nil },
          set: { if !$0 { deleteTarget = nil } }
        ),
        titleVisibility: .visible
      ) {
        Button("削除", role: .destructive) {
          if let folder = deleteTarget { model.deleteFolder(folder.id) }
          deleteTarget = nil
        }
        Button("やめる", role: .cancel) { deleteTarget = nil }
      } message: {
        Text("中の議事録・資料・成果物は削除しません。サブフォルダとファイルは上の階層へ、一番上なら未分類へ移ります。")
      }
      .sheet(item: $moveEntryTarget) { target in
        FolderPickerSheet(target: target, initialMode: .add)
      }
      .sheet(item: $relocateEntryTarget) { target in
        FolderPickerSheet(target: target, initialMode: .move)
      }
      .sheet(item: $shareTarget) { meeting in
        ActivityView(items: [MeetingShareText.make(meeting: meeting, tasks: model.tasks)]) { _ in }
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
    }
    .memoraScreenEntrance()
  }

  // MARK: - Folder browser

  private var folderBrowser: some View {
    let summaries = model.folderSummaries()
    let roots = sortedFolders(model.rootFolders, summaries: summaries)
    let favorites = sortedFolders(model.favoriteFolders, summaries: summaries)
    let rootIDs = Set(roots.map(\.id))
    let favoriteExtras = favorites.filter { !rootIDs.contains($0.id) }
    let unfiledCount = summaries.unfiledEntryCount
    let allCount = summaries.allEntryCount
    let archived = sortedFolders(model.archivedFolders(), summaries: summaries)
    let sharedProjects = model.cloudSharing.sharedProjects

    return Group {
      if !(typeSize.isAccessibilitySize && roots.isEmpty && allCount == 0) {
        VStack(spacing: 0) {
          shortcutRow("未分類", icon: .tray, count: unfiledCount) {
            model.push(.unfiled)
          }
          shortcutRow("すべてのファイル", icon: .docOnDoc, count: allCount) {
            model.push(.allFiles)
          }
          shortcutRow("お気に入り", icon: .starFill, count: favorites.count) {
            model.push(.favoriteFolders)
          }
        }
      }

      if !roots.isEmpty {
        folderHeading
        folderCollection(roots, summaries: summaries, allowsManualReorder: true)
      }

      if !favoriteExtras.isEmpty {
        sectionHeading("お気に入り")
        folderCollection(favoriteExtras, summaries: summaries)
      }

      if roots.isEmpty && allCount == 0 {
        MemoraEmptyState(
          illustration: .folder,
          title: "ライブラリは空です",
          message: "会議を録音するか、資料を取り込むと、フォルダにまとめられます。",
          actionTitle: "フォルダを作成",
          actionIcon: .folderBadgePlus,
          parentProvidesInset: true
        ) {
          presentFolderCreation(parentID: nil)
        }
        .memoraEmptyStateAppear()
        .padding(.top, typeSize.isAccessibilitySize ? 0 : MemoraSpacing.lg)
      }

      if !sharedProjects.isEmpty {
        sectionHeading("チームから共有")
        LazyVStack(spacing: 0) {
          ForEach(sharedProjects) { project in
            MemoraMenuValueLink(value: LibraryRoute.sharedProject(project.id)) {
              HStack(spacing: MemoraSpacing.md) {
                MemoraInterfaceIcon(icon: project.icon)
                VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                  Text(project.name)
                    .font(MemoraTypography.body.weight(.medium))
                    .lineLimit(2)
                  SharedOwnerBadge(ownerName: project.ownerName)
                  Text("記録 \(project.records.count)件 · 閲覧のみ")
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
              .foregroundStyle(MemoraPalette.textPrimary)
            }
          }
        }
      }

      if !model.cloudSharing.sharedRecords.isEmpty {
        sectionHeading("チームから共有された議事録")
        LazyVStack(spacing: 0) {
          ForEach(model.cloudSharing.sharedRecords) { record in
            NavigationLink(value: LibraryRoute.sharedRecord(record.id)) {
              LibraryFileRow(entry: .meeting(record.meeting), folderName: nil,
                               sharedBy: record.ownerName)
                .matchedTransitionSource(id: AnyHashable(record.id), in: zoomNamespace)
            }
            .buttonStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .accessibilityHint("共有された記録を閲覧のみで開きます")
          }
        }
      }

      if !archived.isEmpty {
        DisclosureGroup {
          folderCollection(archived, summaries: summaries)
            .padding(.top, MemoraSpacing.xs)
        } label: {
          MemoraSectionHeading(title: "アーカイブ", detail: "\(archived.count)件")
        }
        .padding(.top, MemoraSpacing.xl)
        .padding(.bottom, MemoraSpacing.sm)
        .tint(MemoraPalette.textPrimary)
      }
    }
  }

  private var libraryOptionsMenu: some View {
    Menu {
      Button("新しいフォルダ", icon: .folderBadgePlus) { presentFolderCreation(parentID: nil) }
        .disabled(model.isRestoring || model.isStoreProtected)
      Button("新しいページ", icon: .docText) { createNewPage() }
        .disabled(model.isRestoring || model.isStoreProtected)
      Button("すべてのファイル", icon: .docOnDoc) {
        model.isSearchActive = false
        model.push(.allFiles)
      }
      Button("未分類", icon: .tray) { model.push(.unfiled) }
      RecorderStatusMenuButton()
      if !selectableFolders.isEmpty {
        Button("選択", icon: .checkmarkCircle) { beginFolderSelection() }
      }
      Divider()
      Button(folderDisplayMode.toggleTitle, icon: folderDisplayMode.toggleIcon) {
        InteractionFeedback.shared.send(.selection)
        folderDisplayModeRaw = (folderDisplayMode == .grid ? FolderDisplayMode.list : .grid).rawValue
      }
      .accessibilityHint("フォルダの表示を切り替えます")
      .accessibilityIdentifier("library.folderDisplayMode")
      Menu("並び替え") {
        Picker("並び替え", selection: folderSortFieldBinding) {
          ForEach(FolderSortField.allCases) { field in
            Text(field.title).tag(field)
          }
        }
        if folderSortField.usesDirection {
          Picker("順序", selection: $folderSortAscending) {
            Text("昇順").tag(true)
            Text("降順").tag(false)
          }
        }
      }
    } label: {
      ToolbarMenuGlyph("ライブラリの表示オプション", icon: .ellipsis)
    }
    .buttonStyle(.plain)
    .tint(MemoraPalette.textPrimary)
    .accessibilityIdentifier("library.options")
  }

  private var folderDisplayMode: FolderDisplayMode {
    FolderDisplayMode(rawValue: folderDisplayModeRaw) ?? .grid
  }

  private var folderSortField: FolderSortField {
    FolderSortField(rawValue: folderSortFieldRaw) ?? .updated
  }

  private var folderSortFieldBinding: Binding<FolderSortField> {
    Binding(get: { folderSortField }, set: { folderSortFieldRaw = $0.rawValue })
  }

  private func sortedFolders(_ folders: [MemoraSpace],
                             summaries: FolderSummaryIndex) -> [MemoraSpace] {
    FolderSorting.sorted(folders, summaries: summaries,
                         field: folderSortField, ascending: folderSortAscending)
  }

  private var folderGridColumns: [GridItem] {
    let count = FolderGridLayout.columnCount(
      containerWidth: browserWidth > 0 ? browserWidth : 335,
      isAccessibilitySize: typeSize.isAccessibilitySize,
      minimumCardWidth: FolderGridLayout.minimumCardWidth,
      spacing: MemoraSpacing.md
    )
    return Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md,
                                     alignment: .top), count: count)
  }

  @ViewBuilder
  private func folderCollection(_ folders: [MemoraSpace],
                                summaries: FolderSummaryIndex,
                                allowsManualReorder: Bool = false) -> some View {
    if folderDisplayMode == .grid && !typeSize.isAccessibilitySize {
      LazyVGrid(columns: folderGridColumns, alignment: .leading, spacing: MemoraSpacing.md) {
        ForEach(folders) { folder in
          folderCard(folder, summary: summaries[folder.id],
                     allowsManualReorder: allowsManualReorder)
            .memoraEnter()
        }
      }
      .transition(reduceMotion ? .identity : .opacity)
    } else {
      LazyVStack(spacing: 0) {
        ForEach(Array(folders.enumerated()), id: \.element.id) { index, folder in
          folderRow(folder, summary: summaries[folder.id],
                    allowsManualReorder: allowsManualReorder)
            .memoraEnter()
          if index < folders.count - 1 {
            MemoraRowDivider(leadingInset: 44 + MemoraSpacing.md)
          }
        }
      }
      .transition(reduceMotion ? .identity : .opacity)
    }
  }

  private func folderCard(_ folder: MemoraSpace, summary: FolderSummary,
                          allowsManualReorder: Bool) -> some View {
    let selected = selectedFolderIDs.contains(folder.id)
    return ZStack(alignment: .topTrailing) {
      if isFolderSelectionMode {
        Button {
          toggleFolderSelection(folder.id)
        } label: {
          LibraryFolderCard(folder: folder, summary: summary, isSelecting: true, isSelected: selected)
        }
        .buttonStyle(MemoraQuietButtonStyle())
      } else {
        NavigationLink(value: LibraryRoute.space(folder.id)) {
          LibraryFolderCard(folder: folder, summary: summary)
            .matchedTransitionSource(id: AnyHashable(folder.id), in: zoomNamespace)
        }
        .buttonStyle(MemoraQuietButtonStyle())
        .contextMenu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        }

        Menu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        } label: {
          Image(icon: .ellipsis)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(folder.name)の操作")
        .tint(MemoraPalette.textPrimary)
      }
    }
  }

  private func sectionHeading(_ title: String, detail: String? = nil) -> some View {
    MemoraSectionHeading(title: title, detail: detail)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.sm)
  }

  private var folderHeading: some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text("フォルダ")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: MemoraSpacing.sm)
      Menu {
        Picker("並び替え", selection: folderSortFieldBinding) {
          ForEach(FolderSortField.allCases) { field in
            Text(field.title).tag(field)
          }
        }
        if folderSortField.usesDirection {
          Picker("順序", selection: $folderSortAscending) {
            Text("昇順").tag(true)
            Text("降順").tag(false)
          }
        }
      } label: {
        HStack(spacing: MemoraSpacing.xxs) {
          Text(folderSortDisplayTitle)
          Image(icon: .chevronDown, size: 14)
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .accessibilityLabel("並び替え")
      .accessibilityValue(folderSortDisplayTitle)
    }
    .padding(.top, MemoraSpacing.xl)
    .padding(.bottom, MemoraSpacing.sm)
    .memoraEnter()
  }

  private var folderSortDisplayTitle: String {
    switch folderSortField {
    case .updated: folderSortAscending ? "古い順" : "新しい順"
    case .created: folderSortAscending ? "作成が古い順" : "作成が新しい順"
    case .name: folderSortAscending ? "名前順" : "名前の逆順"
    case .manual: "手動"
    }
  }

  /// One flat folder row, used in list mode and in search results.
  private func folderRow(_ folder: MemoraSpace, summary: FolderSummary,
                         allowsManualReorder: Bool) -> some View {
    let selected = selectedFolderIDs.contains(folder.id)
    return Group {
      if isFolderSelectionMode {
        Button {
          toggleFolderSelection(folder.id)
        } label: {
          LibraryFolderRow(folder: folder, summary: summary, isSelecting: true, isSelected: selected)
        }
        .buttonStyle(MemoraQuietButtonStyle())
      } else {
        NavigationLink(value: LibraryRoute.space(folder.id)) {
          LibraryFolderRow(folder: folder, summary: summary)
            .matchedTransitionSource(id: AnyHashable(folder.id), in: zoomNamespace)
        }
        .buttonStyle(MemoraQuietButtonStyle())
        .contextMenu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        }
      }
    }
  }

  private var selectableFolders: [MemoraSpace] {
    let roots = model.rootFolders
    let rootIDs = Set(roots.map(\.id))
    let extras = model.favoriteFolders.filter { !rootIDs.contains($0.id) }
    return roots + extras
  }

  private func beginFolderSelection() {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isSearching = false
      isFolderSelectionMode = true
      selectedFolderIDs = []
      model.isFileSelectionActive = true
    }
  }

  private func toggleFolderSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    if selectedFolderIDs.contains(id) { selectedFolderIDs.remove(id) }
    else { selectedFolderIDs.insert(id) }
  }

  private func endFolderSelection() {
    guard isFolderSelectionMode || model.isFileSelectionActive else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isFolderSelectionMode = false
      selectedFolderIDs = []
      if model.isFileSelectionActive { model.isFileSelectionActive = false }
    }
  }

  private var folderSelectionBar: some View {
    HStack(spacing: MemoraSpacing.sm) {
      selectionAction("移動", icon: .arrowUpRightSquare, isEnabled: !selectedFolderIDs.isEmpty) {
        isBulkMovePresented = true
      }
      selectionAction("削除", icon: .trash, isDestructive: true, isEnabled: !selectedFolderIDs.isEmpty) {
        isBulkDeletePresented = true
      }
    }
    .padding(MemoraSpacing.sm)
    .memoraGlass(in: Capsule())
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background, ignoresSafeAreaEdges: .bottom)
    .transition(.move(edge: .bottom).combined(with: .opacity))
  }

  private func selectionAction(_ title: String, icon: MemoraIcon, isDestructive: Bool = false,
                               isEnabled: Bool, action: @escaping () -> Void) -> some View {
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
    .accessibilityValue("\(selectedFolderIDs.count)件を選択")
  }

  private func deleteSelectedFolders() {
    guard !selectedFolderIDs.isEmpty else { return }
    let deleted = model.handlingPersistenceFailureLocally {
      model.deleteFolders(selectedFolderIDs)
    }
    if deleted {
      InteractionFeedback.shared.send(.success)
      endFolderSelection()
    } else {
      InteractionFeedback.shared.send(.error)
      folderSelectionFailure = true
    }
  }

  @ViewBuilder
  private func folderActions(_ folder: MemoraSpace, allowsManualReorder: Bool = false) -> some View {
    Button("開く", icon: .folder) { model.push(.space(folder.id)) }
    Button("サブフォルダを作成", icon: .folderBadgePlus) {
      presentFolderCreation(parentID: folder.id)
    }
    .disabled(model.folderDepth(folder.id) >= MemoraModel.maximumFolderDepth)
    Button(folder.pinnedAt == nil ? "ピン留め" : "ピン留めを解除", icon: .pin) {
      InteractionFeedback.shared.send(.tap)
      if folder.pinnedAt == nil {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45).delay(0.4)) {
          _ = model.pinSpace(folder.id)
        }
      } else {
        withAnimation(reduceMotion ? nil : MemoraMotion.control) { _ = model.unpinSpace(folder.id) }
      }
    }
    Button(folder.isFavorite == true ? "お気に入りを解除" : "お気に入り", icon: .starFill) {
      model.setFolderFavorite(folder.id, isFavorite: folder.isFavorite != true)
    }
    Button("名前を変更", icon: .pencil) { renameTarget = folder }
    Button("移動", icon: .arrowUpRightSquare) { moveTarget = folder }
    if allowsManualReorder, folderSortField == .manual {
      let siblings = model.childFolders(of: folder.parentFolderID)
      let group = FolderSorting.manualGroup(for: folder, in: siblings)
      if let index = group.firstIndex(where: { $0.id == folder.id }) {
        Button("上へ移動", icon: .chevronUp) { model.moveFolderOrder(folder.id, offset: -1) }
          .disabled(index == 0)
        Button("下へ移動", icon: .chevronDown) { model.moveFolderOrder(folder.id, offset: 1) }
          .disabled(index == group.count - 1)
      }
    }
    NavigationLink("自動追加ルール", value: LibraryRoute.folderRules(folder.id))
    Divider()
    Button("削除", icon: .trash, role: .destructive) { deleteTarget = folder }
  }

  private func shortcutRow(
    _ title: String,
    icon: MemoraIcon,
    count: Int,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: 21)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 24, height: 24)
          .accessibilityHidden(true)
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if count > 0 {
          Text("\(count)")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .monospacedDigit()
        }
      }
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowMinHeight, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(count > 0 ? "\(title)、\(count)件" : title)
    .memoraEnter()
  }

  /// A card grows into the screen it opens. Reduce Motion keeps the ordinary
  /// push instead of the zoom.
  @ViewBuilder
  private func destinationView(_ route: LibraryRoute) -> some View {
    if reduceMotion {
      LibraryDestinationView(route: route, zoomNamespace: nil)
    } else if let key = transitionKey(for: route) {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
        .navigationTransition(.zoom(sourceID: key, in: zoomNamespace))
    } else {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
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

  private func createNewPage() {
    guard let page = model.createPage(projectID: nil) else {
      pageCreationFailed = true
      return
    }
    pageEditTarget = page
  }

  private func presentFolderCreation(parentID: UUID?) {
    folderCreationParentID = parentID
    isFolderCreationPresented = true
  }

  // MARK: - Search

  @ViewBuilder
  private func searchResults(_ request: LibrarySearchRequest) -> some View {
    let folders = matchingFolders
    let snapshot = searchState.visible(for: request)
    let isPending = CollectionSearch.hasQuery(query) && snapshot?.isFinal != true
    let localReady = snapshot != nil
    let entries = snapshot?.entries ?? []
    let isSearchingSourceText = isPending && localReady && !model.projectSources.isEmpty

    HStack(spacing: MemoraSpacing.lg) {
      Menu {
        Picker("種類", selection: $kindFilter) {
          ForEach(LibraryKindFilter.allCases) { Text($0.title).tag($0) }
        }
      } label: {
        Label(kindFilter == .all ? "種類" : kindFilter.title, icon: .docOnDoc)
      }
      .accessibilityLabel("検索の種類")

      Menu {
        Picker("期間", selection: $dateFilter) {
          ForEach(LibraryDateFilter.allCases) { Text($0.title).tag($0) }
        }
      } label: {
        Label(dateFilter == .all ? "期間" : dateFilter.title, icon: .calendar)
      }
      .accessibilityLabel("検索の期間")

      Spacer(minLength: 0)
    }
    .font(MemoraTypography.secondary)
    .foregroundStyle(MemoraPalette.textPrimary)
    .padding(.bottom, MemoraSpacing.xs)

    if !folders.isEmpty {
      let summaries = model.folderSummaries()
      sectionHeading("フォルダ", detail: "\(folders.count)件")
      folderCollection(folders, summaries: summaries)
    }

    if !entries.isEmpty || isReadingPhotoText || isSearchingSourceText {
      sectionHeading("ファイル", detail: entries.isEmpty ? nil : "\(entries.count)件")
      LazyVStack(spacing: 0) {
        ForEach(entries) { entry in
          searchEntryRow(entry)
        }
      }
    }

    let people = matchingPeople
    if !people.isEmpty {
      sectionHeading("人物", detail: "\(people.count)件")
      LazyVStack(spacing: 0) {
        ForEach(people) { person in
          NavigationLink(value: LibraryRoute.person(person.id)) {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: .person2, size: MemoraIconMetrics.glyph)
                .frame(width: MemoraIconMetrics.slot, height: MemoraIconMetrics.slot)
                .foregroundStyle(MemoraPalette.textSecondary)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(person.name)
                  .font(MemoraTypography.body.weight(.medium))
                if let note = person.note, !note.isEmpty {
                  Text(note)
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .lineLimit(1)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .navigationLinkIndicatorVisibility(.hidden)
        }
      }
    }

    let sharedRecords = matchingSharedRecords
    if !sharedRecords.isEmpty {
      sectionHeading("チームから共有", detail: "\(sharedRecords.count)件")
      LazyVStack(spacing: 0) {
        ForEach(sharedRecords) { record in
          NavigationLink(value: LibraryRoute.sharedRecord(record.id)) {
            LibraryFileRow(entry: .meeting(record.meeting), folderName: nil,
                             sharedBy: record.ownerName)
              .matchedTransitionSource(id: AnyHashable(record.id), in: zoomNamespace)
          }
          .buttonStyle(.plain)
          .navigationLinkIndicatorVisibility(.hidden)
        }
      }
    }

    if isSearchingSourceText {
      MemoraLoadingLabel(label: "資料の本文を検索しています…", color: MemoraPalette.textSecondary)
        .font(MemoraTypography.secondary)
        .padding(.vertical, MemoraSpacing.sm)
    } else if isPending {
      MemoraSkeleton(rowCount: 2)
        .accessibilityRepresentation { Text("検索中") }
        .padding(.vertical, MemoraSpacing.sm)
    } else if isReadingPhotoText {
      MemoraLoadingLabel(label: "写真の文字を読み取っています…", color: MemoraPalette.textSecondary)
        .font(MemoraTypography.secondary)
        .padding(.vertical, MemoraSpacing.sm)
    }

    if folders.isEmpty && entries.isEmpty && !isPending && !isReadingPhotoText {
      CollectionSearchState(
        title: "見つかりませんでした",
        message: "別の語句を入力してください。",
        clear: { query = "" },
        clearTitle: "検索をやり直す",
        isEmbedded: true
      )
      .padding(.top, MemoraSpacing.lg)
    }
  }

  private var matchingFolders: [MemoraSpace] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    let matches = model.spaces.filter {
      $0.archivedAt == nil && CollectionSearch.matches(trimmed, fields: [$0.name])
    }
    return sortedFolders(matches, summaries: model.folderSummaries())
  }

  /// Local title and body matches, plus the source-text and photo indexes the
  /// app already keeps. Nothing is read again until a query exists.
  private var matchingPeople: [Person] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return model.people
      .filter { CollectionSearch.matches(trimmed, fields: [$0.name, $0.note ?? ""]) }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  private var matchingSharedRecords: [SharedRecord] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return model.cloudSharing.sharedRecords.filter {
      CollectionSearch.matches(trimmed, fields: [$0.meeting.displayTitle, $0.ownerName])
    }
  }

  private var searchRequest: LibrarySearchRequest {
    let source = model.sourceSearchRequest(for: query)
    return LibrarySearchRequest(query: query, sourceRequest: source,
      revision: model.collectionSearchRevision, mediaRevision: model.mediaSearchRevision,
      kindFilter: kindFilter, dateFilter: dateFilter)
  }

  private func isCurrentSearch(_ request: LibrarySearchRequest) -> Bool {
    !Task.isCancelled
      && searchRequest == request
      && model.sourceSearchRequest(for: request.query) == request.sourceRequest
      && model.collectionSearchRevision == request.revision
      && model.mediaSearchRevision == request.mediaRevision
  }

  @MainActor
  private func runSearch(_ request: LibrarySearchRequest) async {
    let start = Date()
    let trimmed = request.query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard CollectionSearch.hasQuery(trimmed) else {
      searchState.clear()
      return
    }
    // Structured children cancel with this view task when the query changes.
    // The snapshot carries its request, so stale results are never shown for
    // another query even when the query returns to an earlier value.
    async let sources = model.matchingSourceIDs(query: trimmed)
    let localRefs = await model.localLibraryMatches(
      query: trimmed, folderScope: nil, includesDocuments: true)
    guard isCurrentSearch(request) else { return }
    let localStartedAt = Date()
    let localFiltered = localRefs.filter {
      request.kindFilter.includes($0.kind) && request.dateFilter.includes($0.date)
    }
    let localOrdered = localFiltered.sorted(by: LibraryEntryRef.newestFirst)
    let localEntries = localOrdered.compactMap { model.libraryEntry(for: $0) }
    guard isCurrentSearch(request) else { return }
    searchState.publishLocal(request: request, refs: localOrdered, entries: localEntries)
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "検索（ローカル表示）",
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
    guard isCurrentSearch(request) else { return }
    let mergeStartedAt = Date()
    let photoIDs = model.photoRecordIDs(matching: trimmed)
    var seen = Set(localOrdered)
    var additions: [LibraryEntryRef] = []
    for id in photoIDs where request.kindFilter.includes(.meeting) {
      if let ref = model.libraryEntryRef(kind: .meeting, id: id),
         request.dateFilter.includes(ref.date), seen.insert(ref).inserted {
        additions.append(ref)
      }
    }
    if request.kindFilter.includes(.source) {
      for id in sourceIDs {
        if let ref = model.libraryEntryRef(kind: .source, id: id),
           request.dateFilter.includes(ref.date), seen.insert(ref).inserted {
          additions.append(ref)
        }
      }
    }
    let sortStartedAt = Date()
    let ordered = additions.isEmpty ? localOrdered : localOrdered.mergedNewestFirst(with: additions)
    let sortMilliseconds = Date.now.timeIntervalSince(sortStartedAt) * 1_000
    let entries: [LibraryEntry]
    if additions.isEmpty, let snapshot = searchState.visible(for: request) {
      entries = snapshot.entries
    } else {
      entries = ordered.compactMap { model.libraryEntry(for: $0) }
    }
    let mergeMilliseconds = Date.now.timeIntervalSince(mergeStartedAt) * 1_000
    guard isCurrentSearch(request) else { return }
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "検索（ライブラリ照合）",
      milliseconds: mergeMilliseconds,
      count: entries.count
    )
    PerformanceLog.recordFromAnyThread(
      "検索（並べ替え）",
      milliseconds: sortMilliseconds,
      count: ordered.count
    )
    #endif
    searchState.publishFinal(request: request, refs: ordered, entries: entries)
  }

  private func searchEntryRow(_ entry: LibraryEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.push(entry.route)
    } label: {
      LibraryFileRow(entry: entry, folderName: entryFolderName(entry))
        .matchedTransitionSource(id: entry.transitionID, in: zoomNamespace)
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
      if let target = folderTarget(for: entry) {
        Button("フォルダに追加", icon: .folder) { moveEntryTarget = target }
        Button("フォルダへ移動", icon: .arrowUpRightSquare) { relocateEntryTarget = target }
      }
      if case .meeting(let meeting) = entry {
        Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
        Divider()
        Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
      }
    }
  }

  private func entryFolderName(_ entry: LibraryEntry) -> String? {
    guard let id = entry.folderIDs.first, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  private func folderTarget(for entry: LibraryEntry) -> FolderTarget? {
    switch entry {
    case .meeting(let meeting): .meeting(meeting.id)
    case .document(let document): .document(document.id)
    case .source(let source): .source(source.id)
    }
  }

  private var photoSearchGeneration: UUID? {
    guard isSearching, model.selectedTab == .library, model.libraryPath.isEmpty,
          !model.isToolsPresented, !model.isRecording, !model.isRestoring,
          !model.isStoreProtected, model.currentTeamID == nil,
          scenePhase == .active else { return nil }
    return model.aiWorkspaceGeneration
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
    case .minutes: "議事録"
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
