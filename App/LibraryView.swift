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
  @State private var isFolderCreationPresented = false
  @State private var folderCreationParentID: UUID?
  @State private var renameTarget: MemoraSpace?
  @State private var moveTarget: MemoraSpace?
  @State private var deleteTarget: MemoraSpace?
  @State private var moveEntryTarget: FolderTarget?
  @State private var shareTarget: Meeting?
  @State private var matchingSourceIDs: Set<UUID> = []
  @State private var completedSourceRequest: SourceSearchRequest?
  @State private var pageEditTarget: MemoraDocument?
  @State private var pageCreationFailed = false
  @State private var isReadingPhotoText = false
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model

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
            searchResults
          } else {
            folderBrowser
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, ProjectLayout.horizontalInset)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, model.bottomContentClearance)
      }
      .scrollDismissesKeyboard(.immediately)
      .memoraAppear()
      .background(MemoraPalette.background)
      .navigationTitle("ライブラリ")
      .navigationBarTitleDisplayMode(.inline)
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ライブラリを検索", selection: nil)
      .toolbar {
        ToolbarActionItem(placement: .topBarLeading) {
          ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
        }
        ToolbarItem(placement: .topBarTrailing) {
          RecorderStatusToolbarButton(compactWhenDisconnected: true)
        }
        ToolbarItem(placement: .topBarTrailing) {
          if !typeSize.isAccessibilitySize {
            ToolbarIconButton("ライブラリを検索", icon: .magnifyingglass) { isSearching = true }
          }
        }
        ToolbarItem(placement: .topBarTrailing) {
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
            Divider()
            Picker("種類", selection: $kindFilter) {
              ForEach(LibraryKindFilter.allCases) { Text($0.title).tag($0) }
            }
          } label: {
            Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .tint(MemoraPalette.textPrimary)
          .accessibilityLabel("ライブラリの表示オプション")
          .accessibilityIdentifier("library.options")
        }
      }
      .task(id: sourceSearchRequest) { [request = sourceSearchRequest] in
        guard CollectionSearch.hasQuery(request.query), request.hasSources else { return }
        guard completedSourceRequest != request else { return }
        let matches = await model.matchingSourceIDs(query: request.query)
        guard !Task.isCancelled, sourceSearchRequest == request else { return }
        matchingSourceIDs = matches
        completedSourceRequest = request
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
      .sheet(isPresented: $isFolderCreationPresented) {
        FolderCreationSheet(parentID: folderCreationParentID) { id in
          model.push(.space(id))
        }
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
        Button("キャンセル", role: .cancel) { deleteTarget = nil }
      } message: {
        Text("中の議事録・資料・成果物は削除しません。サブフォルダとファイルは上の階層へ、一番上なら未分類へ移ります。")
      }
      .sheet(item: $moveEntryTarget) { target in
        FolderPickerSheet(target: target, initialMode: .move)
      }
      .sheet(item: $shareTarget) { meeting in
        ActivityView(items: [MeetingShareText.make(meeting: meeting, tasks: model.tasks)]) {}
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
      }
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
  }

  // MARK: - Folder browser

  private var folderBrowser: some View {
    let counts = model.folderEntryCounts()
    let roots = model.rootFolders
    let favorites = model.favoriteFolders
    let rootIDs = Set(roots.map(\.id))
    let favoriteExtras = favorites.filter { !rootIDs.contains($0.id) }
    let unfiledCount = model.unfiledEntries().count
    let allCount = model.allLibraryEntries().count
    let archived = model.archivedFolders()
    let sharedProjects = model.cloudSharing.sharedProjects

    return Group {
      if !roots.isEmpty {
        sectionHeading("フォルダ", detail: roots.count > 0 ? "\(roots.count)件" : nil)
        LazyVGrid(columns: folderColumns, alignment: .leading, spacing: MemoraSpacing.md) {
          ForEach(roots) { folder in
            folderCard(folder, counts: counts)
          }
        }
        .padding(.top, MemoraSpacing.xs)
      }

      if !favoriteExtras.isEmpty {
        sectionHeading("お気に入り")
        LazyVGrid(columns: folderColumns, alignment: .leading, spacing: MemoraSpacing.md) {
          ForEach(favoriteExtras) { folder in
            folderCard(folder, counts: counts)
          }
        }
        .padding(.top, MemoraSpacing.xs)
      }

      sectionHeading(roots.isEmpty ? "ライブラリ" : "ほかの見方")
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

      if roots.isEmpty && allCount == 0 {
        MemoraEmptyState(
          icon: .folder,
          title: "ライブラリは空です",
          message: "会議を録音するか、資料を取り込むと、フォルダにまとめられます。",
          actionTitle: "フォルダを作成",
          actionIcon: .folderBadgePlus
        ) {
          presentFolderCreation(parentID: nil)
        }
        .padding(.top, MemoraSpacing.lg)
      }

      if !sharedProjects.isEmpty {
        sectionHeading("チームから共有")
        LazyVStack(spacing: 0) {
          ForEach(sharedProjects) { project in
            NavigationLink(value: LibraryRoute.sharedProject(project.id)) {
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
              .frame(minHeight: 56, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }

      if !model.cloudSharing.sharedRecords.isEmpty {
        sectionHeading("チームから共有された議事録")
        LazyVStack(spacing: MemoraSpacing.md) {
          ForEach(model.cloudSharing.sharedRecords) { record in
            NavigationLink(value: LibraryRoute.sharedRecord(record.id)) {
              LibraryEntryCard(entry: .meeting(record.meeting), folderName: nil,
                               sharedBy: record.ownerName)
                .matchedTransitionSource(id: AnyHashable(record.id), in: zoomNamespace)
            }
            .buttonStyle(.plain)
            .accessibilityHint("共有された記録を閲覧のみで開きます")
          }
        }
      }

      if !archived.isEmpty {
        DisclosureGroup {
          LazyVStack(spacing: 0) {
            ForEach(archived) { folder in
              folderRow(folder, counts: counts)
            }
          }
        } label: {
          sectionHeading("アーカイブ", detail: "\(archived.count)件")
        }
        .tint(MemoraPalette.textPrimary)
      }
    }
  }

  private func sectionHeading(_ title: String, detail: String? = nil) -> some View {
    MemoraSectionHeading(title: title, detail: detail)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.sm)
  }

  private var folderColumns: [GridItem] {
    let count = typeSize.isAccessibilitySize ? 1 : 2
    return Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.md, alignment: .top),
                 count: count)
  }

  /// A root folder reads as a space, not a row. The cover keeps the brand’s
  /// stable per-folder artwork, and the card leaves room for the name to wrap.
  private func folderCard(_ folder: MemoraSpace, counts: [UUID: Int]) -> some View {
    let count = counts[folder.id] ?? 0
    let childCount = model.childFolders(of: folder.id).count
    return NavigationLink(value: LibraryRoute.space(folder.id)) {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          MemoraProjectCover(
            projectID: folder.id,
            width: typeSize.isAccessibilitySize ? 72 : 60,
            height: typeSize.isAccessibilitySize ? 40 : 34
          )
          Spacer(minLength: 0)
          if folder.isFavorite == true {
            Image(icon: .starFill, size: 12)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
          }
        }
        Spacer(minLength: MemoraSpacing.sm)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(folder.name)
            .font(MemoraTypography.body.weight(.semibold))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
            .fixedSize(horizontal: false, vertical: true)
          Text(folderDetail(count: count, childCount: childCount, isFavorite: false))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? 0 : 150,
             alignment: .topLeading)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .strokeBorder(MemoraPalette.border, lineWidth: 1)
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .matchedTransitionSource(id: AnyHashable(folder.id), in: zoomNamespace)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityHint("フォルダを開きます")
    .contextMenu { folderActions(folder) }
    .overlay(alignment: .topTrailing) {
      if !typeSize.isAccessibilitySize {
        Menu { folderActions(folder) } label: {
          Image(icon: .ellipsis)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(folder.name)の操作")
        .tint(MemoraPalette.textPrimary)
        .padding(MemoraSpacing.xs)
      }
    }
  }

  /// The compact form, kept for search results and the archive disclosure.
  private func folderRow(_ folder: MemoraSpace, counts: [UUID: Int]) -> some View {
    let count = counts[folder.id] ?? 0
    let childCount = model.childFolders(of: folder.id).count
    return HStack(spacing: 0) {
      NavigationLink(value: LibraryRoute.space(folder.id)) {
        HStack(spacing: MemoraSpacing.md) {
          MemoraProjectCover(
            projectID: folder.id,
            width: typeSize.isAccessibilitySize ? 64 : 44,
            height: typeSize.isAccessibilitySize ? 36 : 25
          )
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(folder.name)
              .font(MemoraTypography.body.weight(.medium))
              .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
              .fixedSize(horizontal: false, vertical: true)
            Text(folderDetail(count: count, childCount: childCount, isFavorite: folder.isFavorite == true))
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Image(icon: .chevronRight, size: 12)
            .foregroundStyle(MemoraPalette.textSecondary)
            .accessibilityHidden(true)
        }
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .contentShape(Rectangle())
        .matchedTransitionSource(id: AnyHashable(folder.id), in: zoomNamespace)
      }
      .buttonStyle(.plain)
      .accessibilityElement(children: .combine)
      .accessibilityHint("フォルダを開きます")
      .contextMenu { folderActions(folder) }

      if !typeSize.isAccessibilitySize {
        Menu { folderActions(folder) } label: {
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

  private func folderDetail(count: Int, childCount: Int, isFavorite: Bool) -> String {
    var parts: [String] = []
    if count > 0 { parts.append("\(count)件") }
    if childCount > 0 { parts.append("フォルダ\(childCount)件") }
    if isFavorite { parts.append("お気に入り") }
    return parts.isEmpty ? "空のフォルダ" : parts.joined(separator: " · ")
  }

  @ViewBuilder
  private func folderActions(_ folder: MemoraSpace) -> some View {
    Button("開く", icon: .folder) { model.push(.space(folder.id)) }
    Button("サブフォルダを作成", icon: .folderBadgePlus) {
      presentFolderCreation(parentID: folder.id)
    }
    .disabled(model.folderDepth(folder.id) >= MemoraModel.maximumFolderDepth)
    Button(folder.isFavorite == true ? "お気に入りを解除" : "お気に入り", icon: .starFill) {
      model.setFolderFavorite(folder.id, isFavorite: folder.isFavorite != true)
    }
    Button("名前を変更", icon: .pencil) { renameTarget = folder }
    Button("移動", icon: .arrowUpRightSquare) { moveTarget = folder }
    let siblings = model.childFolders(of: folder.parentFolderID)
    if let index = siblings.firstIndex(where: { $0.id == folder.id }) {
      Button("上へ移動", icon: .chevronUp) { model.moveFolderOrder(folder.id, offset: -1) }
        .disabled(index == 0)
      Button("下へ移動", icon: .chevronDown) { model.moveFolderOrder(folder.id, offset: 1) }
        .disabled(index == siblings.count - 1)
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
        Image(icon: icon, size: 18)
          .frame(width: ProjectLayout.iconSide, height: 24)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(title)
          .font(MemoraTypography.body.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if count > 0 {
          Text("\(count)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        Image(icon: .chevronRight, size: 12)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)
      }
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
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
  private var searchResults: some View {
    let folders = matchingFolders
    let entries = matchingEntries
    let isSearchingSourceText = CollectionSearch.hasQuery(query)
      && completedSourceRequest != sourceSearchRequest && !model.projectSources.isEmpty

    if !folders.isEmpty {
      sectionHeading("フォルダ", detail: "\(folders.count)件")
      LazyVStack(spacing: 0) {
        ForEach(folders) { folder in
          folderRow(folder, counts: model.folderEntryCounts())
        }
      }
    }

    if !entries.isEmpty || isReadingPhotoText || isSearchingSourceText {
      sectionHeading("ファイル", detail: entries.isEmpty ? nil : "\(entries.count)件")
      LazyVStack(spacing: MemoraSpacing.md) {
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
              Image(icon: .person2, size: 18)
                .frame(width: ProjectLayout.iconSide, height: 24)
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
            .frame(minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
        }
      }
    }

    let sharedRecords = matchingSharedRecords
    if !sharedRecords.isEmpty {
      sectionHeading("チームから共有", detail: "\(sharedRecords.count)件")
      LazyVStack(spacing: MemoraSpacing.md) {
        ForEach(sharedRecords) { record in
          NavigationLink(value: LibraryRoute.sharedRecord(record.id)) {
            LibraryEntryCard(entry: .meeting(record.meeting), folderName: nil,
                             sharedBy: record.ownerName)
              .matchedTransitionSource(id: AnyHashable(record.id), in: zoomNamespace)
          }
          .buttonStyle(.plain)
        }
      }
    }

    if isSearchingSourceText {
      ProgressView("資料の本文を検索しています…")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.vertical, MemoraSpacing.sm)
    } else if isReadingPhotoText {
      ProgressView("写真の文字を読み取っています…")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.vertical, MemoraSpacing.sm)
    }

    if folders.isEmpty && entries.isEmpty && !isSearchingSourceText && !isReadingPhotoText {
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
    return model.spaces
      .filter { $0.archivedAt == nil && CollectionSearch.matches(trimmed, fields: [$0.name]) }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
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

  private var matchingEntries: [LibraryEntry] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    var entries = model.libraryEntries(matching: trimmed)
    var seen = Set(entries.map(\.id))

    let photoMatches = model.photoRecordIDs(matching: trimmed)
    for meeting in model.meetings where photoMatches.contains(meeting.id) {
      let entry = LibraryEntry.meeting(meeting)
      if seen.insert(entry.id).inserted { entries.append(entry) }
    }

    if completedSourceRequest == sourceSearchRequest, !matchingSourceIDs.isEmpty {
      for source in model.projectSources where matchingSourceIDs.contains(source.id) {
        let entry = LibraryEntry.source(source)
        if seen.insert(entry.id).inserted { entries.append(entry) }
      }
    }

    return LibraryEntry.ordered(entries.filter { kindFilter.includes($0) })
  }

  private func searchEntryRow(_ entry: LibraryEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.push(entry.route)
    } label: {
      LibraryEntryCard(entry: entry, folderName: entryFolderName(entry))
        .matchedTransitionSource(id: entry.transitionID, in: zoomNamespace)
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
      if let target = folderTarget(for: entry) {
        Button("フォルダに追加", icon: .folder) { moveEntryTarget = target }
      }
      if case .meeting(let meeting) = entry {
        Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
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

  private var sourceSearchRequest: SourceSearchRequest {
    SourceSearchRequest.make(query: query, sources: model.projectSources,
      workspaceGeneration: model.aiWorkspaceGeneration)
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
    case .documents: "成果物・ノート"
    case .sources: "資料"
    }
  }

  func includes(_ entry: LibraryEntry) -> Bool {
    switch self {
    case .all:
      return true
    case .minutes:
      if case .meeting = entry { return true }
      return false
    case .documents:
      if case .document = entry { return true }
      return false
    case .sources:
      if case .source = entry { return true }
      return false
    }
  }
}
