import SwiftUI

extension LibraryView {
  // MARK: - Search

  @ViewBuilder
  func searchResults(_ request: LibrarySearchRequest) -> some View {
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
              .memoraZoomSource(id: AnyHashable(record.id), in: zoomNamespace)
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

  var matchingFolders: [MemoraSpace] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    let matches = model.spaces.filter {
      $0.archivedAt == nil && CollectionSearch.matches(trimmed, fields: [$0.name])
    }
    return sortedFolders(matches, summaries: model.folderSummaries())
  }

  /// Local title and body matches, plus the source-text and photo indexes the
  /// app already keeps. Nothing is read again until a query exists.
  var matchingPeople: [Person] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return model.people
      .filter { CollectionSearch.matches(trimmed, fields: [$0.name, $0.note ?? ""]) }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  var matchingSharedRecords: [SharedRecord] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return model.cloudSharing.sharedRecords.filter {
      CollectionSearch.matches(trimmed, fields: [$0.meeting.displayTitle, $0.ownerName])
    }
  }

  var searchRequest: LibrarySearchRequest {
    let source = model.sourceSearchRequest(for: query)
    return LibrarySearchRequest(query: query, sourceRequest: source,
      revision: model.collectionSearchRevision, mediaRevision: model.mediaSearchRevision,
      kindFilter: kindFilter, dateFilter: dateFilter)
  }

  func isCurrentSearch(_ request: LibrarySearchRequest) -> Bool {
    !Task.isCancelled
      && searchRequest == request
      && model.sourceSearchRequest(for: request.query) == request.sourceRequest
      && model.collectionSearchRevision == request.revision
      && model.mediaSearchRevision == request.mediaRevision
  }

  @MainActor
  func runSearch(_ request: LibrarySearchRequest) async {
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

  func searchEntryRow(_ entry: LibraryEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.push(entry.route)
    } label: {
      LibraryFileRow(entry: entry, folderName: entryFolderName(entry),
                     folderTone: model.tone(forFolder: entry.folderIDs.first))
        .memoraZoomSource(id: entry.transitionID, in: zoomNamespace)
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

  func entryFolderName(_ entry: LibraryEntry) -> String? {
    guard let id = entry.folderIDs.first, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  func folderTarget(for entry: LibraryEntry) -> FolderTarget? {
    switch entry {
    case .meeting(let meeting): .meeting(meeting.id)
    case .document(let document): .document(document.id)
    case .source(let source): .source(source.id)
    }
  }

  var photoSearchGeneration: UUID? {
    guard isSearching, model.selectedTab == .library, model.libraryPath.isEmpty,
          !model.isToolsPresented, !model.isRecording, !model.isRestoring,
          !model.isStoreProtected, model.currentTeamID == nil,
          scenePhase == .active else { return nil }
    return model.aiWorkspaceGeneration
  }
}
