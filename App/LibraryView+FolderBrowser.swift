import SwiftUI

extension LibraryView {
  // MARK: - Folder browser

  var folderBrowser: some View {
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
        sectionHeading("チームから共有されたノート")
        LazyVStack(spacing: 0) {
          ForEach(model.cloudSharing.sharedRecords) { record in
            NavigationLink(value: LibraryRoute.sharedRecord(record.id)) {
              LibraryFileRow(entry: .meeting(record.meeting), folderName: nil,
                               sharedBy: record.ownerName)
                .memoraZoomSource(id: AnyHashable(record.id), in: zoomNamespace)
            }
            .buttonStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .accessibilityHint("共有されたノートを閲覧のみで開きます")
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

  var libraryOptionsMenu: some View {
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

  var folderDisplayMode: FolderDisplayMode {
    FolderDisplayMode(rawValue: folderDisplayModeRaw) ?? .grid
  }

  var folderSortField: FolderSortField {
    FolderSortField(rawValue: folderSortFieldRaw) ?? .updated
  }

  var folderSortFieldBinding: Binding<FolderSortField> {
    Binding(get: { folderSortField }, set: { folderSortFieldRaw = $0.rawValue })
  }

  func sortedFolders(_ folders: [MemoraSpace],
                             summaries: FolderSummaryIndex) -> [MemoraSpace] {
    FolderSorting.sorted(folders, summaries: summaries,
                         field: folderSortField, ascending: folderSortAscending)
  }

  var folderGridColumns: [GridItem] {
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
  func folderCollection(_ folders: [MemoraSpace],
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

  func folderCard(_ folder: MemoraSpace, summary: FolderSummary,
                          allowsManualReorder: Bool) -> some View {
    let selected = selectedFolderIDs.contains(folder.id)
    return ZStack(alignment: .topTrailing) {
      if isFolderSelectionMode {
        Button {
          toggleFolderSelection(folder.id)
        } label: {
          LibraryFolderCard(folder: folder, summary: summary, tone: model.tone(for: folder), isSelecting: true, isSelected: selected)
        }
        .buttonStyle(MemoraQuietButtonStyle())
      } else {
        NavigationLink(value: LibraryRoute.space(folder.id)) {
          LibraryFolderCard(folder: folder, summary: summary, tone: model.tone(for: folder))
            .memoraZoomSource(id: AnyHashable(folder.id), in: zoomNamespace)
        }
        .buttonStyle(MemoraQuietButtonStyle())
        .contextMenu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        }

        Menu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        } label: {
          Image(icon: .ellipsis)
            .foregroundStyle(.memoraQuiet)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
            .memoraToneContents(model.tone(for: folder))
        }
        .accessibilityLabel("\(folder.name)の操作")
        .tint(MemoraPalette.textPrimary)
      }
    }
  }

  func sectionHeading(_ title: String, detail: String? = nil) -> some View {
    MemoraSectionHeading(title: title, detail: detail)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.sm)
  }

  var folderHeading: some View {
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
    .padding(.top, MemoraSpacing.md)
    .padding(.bottom, MemoraSpacing.sm)
    .memoraEnter()
  }

  var folderSortDisplayTitle: String {
    switch folderSortField {
    case .updated: folderSortAscending ? "古い順" : "新しい順"
    case .created: folderSortAscending ? "作成が古い順" : "作成が新しい順"
    case .name: folderSortAscending ? "名前順" : "名前の逆順"
    case .manual: "手動"
    }
  }

  /// One flat folder row, used in list mode and in search results.
  func folderRow(_ folder: MemoraSpace, summary: FolderSummary,
                         allowsManualReorder: Bool) -> some View {
    let selected = selectedFolderIDs.contains(folder.id)
    return Group {
      if isFolderSelectionMode {
        Button {
          toggleFolderSelection(folder.id)
        } label: {
          LibraryFolderRow(folder: folder, summary: summary, tone: model.tone(for: folder), isSelecting: true, isSelected: selected)
        }
        .buttonStyle(MemoraQuietButtonStyle())
      } else {
        NavigationLink(value: LibraryRoute.space(folder.id)) {
          LibraryFolderRow(folder: folder, summary: summary, tone: model.tone(for: folder))
            .memoraZoomSource(id: AnyHashable(folder.id), in: zoomNamespace)
        }
        .buttonStyle(MemoraQuietButtonStyle())
        .contextMenu {
          folderActions(folder, allowsManualReorder: allowsManualReorder)
        }
      }
    }
  }

  var selectableFolders: [MemoraSpace] {
    let roots = model.rootFolders
    let rootIDs = Set(roots.map(\.id))
    let extras = model.favoriteFolders.filter { !rootIDs.contains($0.id) }
    return roots + extras
  }

  func beginFolderSelection() {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isSearching = false
      isFolderSelectionMode = true
      selectedFolderIDs = []
      model.isFileSelectionActive = true
    }
  }

  func toggleFolderSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    if selectedFolderIDs.contains(id) { selectedFolderIDs.remove(id) }
    else { selectedFolderIDs.insert(id) }
  }

  func endFolderSelection() {
    guard isFolderSelectionMode || model.isFileSelectionActive else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isFolderSelectionMode = false
      selectedFolderIDs = []
      if model.isFileSelectionActive { model.isFileSelectionActive = false }
    }
  }

  var folderSelectionBar: some View {
    HStack(spacing: MemoraSpacing.sm) {
      selectionAction("移動", icon: .arrowUpRightSquare, isEnabled: !selectedFolderIDs.isEmpty) {
        isBulkMovePresented = true
      }
      selectionAction("削除", icon: .trash, isDestructive: true, isEnabled: !selectedFolderIDs.isEmpty) {
        deleteSelectedFolders()
      }
    }
    .padding(MemoraSpacing.sm)
    .memoraGlass(in: Capsule())
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.background, ignoresSafeAreaEdges: .bottom)
    .transition(.move(edge: .bottom).combined(with: .opacity))
  }

  func selectionAction(_ title: String, icon: MemoraIcon, isDestructive: Bool = false,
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

  func deleteSelectedFolders() {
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
  func folderActions(_ folder: MemoraSpace, allowsManualReorder: Bool = false) -> some View {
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
    Button("削除", icon: .trash, role: .destructive) { model.deleteFolder(folder.id) }
  }

  func shortcutRow(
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
  func destinationView(_ route: LibraryRoute) -> some View {
    if reduceMotion {
      LibraryDestinationView(route: route, zoomNamespace: nil)
    } else if let key = transitionKey(for: route) {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
        .navigationTransition(.zoom(sourceID: key, in: zoomNamespace))
    } else {
      LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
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

  func createNewPage() {
    guard let page = model.createPage(projectID: nil) else {
      pageCreationFailed = true
      return
    }
    pageEditTarget = page
  }

  func presentFolderCreation(parentID: UUID?) {
    folderCreationParentID = parentID
    isFolderCreationPresented = true
  }
}
