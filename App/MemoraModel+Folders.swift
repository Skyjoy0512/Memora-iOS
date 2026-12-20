import Foundation

extension MemoraModel {
  /// The folder tree stops where a person can still keep its place in their
  /// head. The limit is checked when a folder is created or moved, so a stored
  /// tree can always be read and repaired.
  static let maximumFolderDepth = 5

  // MARK: - Folder summaries

  /// Builds the counts and latest activity for every folder in one pass over
  /// the stored records. Cached until a record or folder collection changes, so
  /// grid cards and list rows never rescan the library per item.
  func folderSummaries() -> FolderSummaryIndex {
    if let cached = folderSummaryCache { return cached }
    var index = FolderSummaryIndex()
    for space in spaces {
      index.register(space.id, activity: space.updatedAt ?? space.createdAt)
      if let parentID = space.parentFolderID {
        index.register(parentID)
        index.addChildFolder(to: parentID)
      }
    }
    for meeting in meetings {
      for folderID in meeting.folderIDs {
        index.recordMeeting(folderID, date: meeting.createdAt)
      }
    }
    for document in documents {
      for folderID in document.folderIDs {
        index.recordDocument(folderID, date: document.updatedAt)
      }
    }
    for source in projectSources {
      for folderID in source.folderIDs {
        index.recordSource(folderID, date: source.updatedAt)
      }
    }
    folderSummaryCache = index
    return index
  }

  // MARK: - Reading the tree

  /// Top-level folders, in the order the person arranged them.
  var rootFolders: [MemoraSpace] {
    childFolders(of: nil)
  }

  var favoriteFolders: [MemoraSpace] {
    spaces
      .filter { $0.isFavorite == true && $0.archivedAt == nil }
      .sorted(by: folderOrder)
  }

  func childFolders(of parentID: UUID?) -> [MemoraSpace] {
    FolderHierarchy.children(of: parentID, in: spaces)
  }

  func archivedFolders() -> [MemoraSpace] {
    spaces.filter { $0.archivedAt != nil }.sorted(by: folderOrder)
  }

  /// Root is 1. A folder whose parent is gone is treated as a root.
  func folderDepth(_ id: UUID) -> Int {
    FolderHierarchy.depth(of: id, in: spaces)
  }

  /// The folders above this one, nearest first.
  func folderAncestors(_ id: UUID) -> [MemoraSpace] {
    FolderHierarchy.ancestors(of: id, in: spaces)
  }

  /// Root first, ending with this folder. Used for the compact location line.
  func folderPath(_ id: UUID) -> [MemoraSpace] {
    folderAncestors(id).reversed() + [space(id: id)].compactMap { $0 }
  }

  /// This folder and every folder below it.
  func descendantFolderIDs(of id: UUID) -> Set<UUID> {
    if let cached = folderSubtreeCache[id] { return cached }
    let result = FolderHierarchy.subtree(of: id, in: spaces)
    folderSubtreeCache[id] = result
    return result
  }

  func folderSubtreesByRoot() -> [UUID: Set<UUID>] {
    var cache: [UUID: Set<UUID>] = [:]
    for folder in spaces where folder.parentFolderID == nil {
      cache[folder.id] = descendantFolderIDs(of: folder.id)
    }
    return cache
  }

  /// The folders a folder's AI reads. A folder can narrow this to itself when a
  /// parent holds unrelated material.
  func aiEvidenceFolderIDs(for folderID: UUID) -> Set<UUID> {
    guard space(id: folderID)?.includesSubfoldersInAI != false else { return [folderID] }
    return descendantFolderIDs(of: folderID)
  }

  @discardableResult
  func setFolderIncludesSubfoldersInAI(_ id: UUID, _ includes: Bool) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }),
          spaces[index].includesSubfoldersInAI != includes else {
      return spaces.contains(where: { $0.id == id })
    }
    var candidate = spaces
    candidate[index].includesSubfoldersInAI = includes
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  /// True when `folderID` is inside `ancestorID`'s subtree, including itself.
  func folder(_ folderID: UUID, isInside ancestorID: UUID) -> Bool {
    folderID == ancestorID || descendantFolderIDs(of: ancestorID).contains(folderID)
  }

  /// A folder's display location: "親 / 子" without the root when it is home.
  func folderLocationName(_ id: UUID) -> String {
    let path = folderPath(id)
    guard path.count > 1 else { return path.first?.name ?? "未分類" }
    return path.map(\.name).joined(separator: " / ")
  }

  // MARK: - Entries

  /// Everything filed directly in one folder, newest first.
  func entries(inFolder folderID: UUID) -> [LibraryEntry] {
    entryList { $0.folderIDs.contains(folderID) }
  }

  /// Everything filed in a folder or any folder below it. The AI uses this
  /// range; the folder screen shows direct children as subfolder rows.
  func entries(inFolderTree folderID: UUID) -> [LibraryEntry] {
    let folders = descendantFolderIDs(of: folderID)
    return entryList { entry in entry.folderIDs.contains { folders.contains($0) } }
  }

  /// Entries that are in no folder at all, including references to folders
  /// that no longer exist.
  func unfiledEntries() -> [LibraryEntry] {
    let folderIDs = Set(spaces.map(\.id))
    return entryList { entry in
      entry.folderIDs.allSatisfy { !folderIDs.contains($0) }
    }
  }

  func allLibraryEntries() -> [LibraryEntry] {
    entryList { _ in true }
  }

  /// Search over titles and locally stored preview text. Bodies with their own
  /// index (PDF, web, YouTube, photo OCR) are added by the caller with the
  /// existing asynchronous searches.
  func libraryEntries(matching query: String) -> [LibraryEntry] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return LibraryEntry.ordered(
      allLibraryEntries().filter { entry in
        entry.matches(trimmed) || {
          guard case .meeting(let meeting) = entry else { return false }
          return CollectionSearch.matches(trimmed, fields: [searchText(for: meeting)])
        }()
      }
    )
  }

  private func entryList(_ include: (LibraryEntry) -> Bool) -> [LibraryEntry] {
    var entries: [LibraryEntry] = []
    entries.reserveCapacity(meetings.count + projectSources.count + documents.count)
    for meeting in meetings where include(.meeting(meeting)) {
      entries.append(.meeting(meeting))
    }
    for source in projectSources where include(.source(source)) {
      entries.append(.source(source))
    }
    for document in documents where include(.document(document)) {
      entries.append(.document(document))
    }
    return LibraryEntry.ordered(entries)
  }

  private func folderOrder(_ first: MemoraSpace, _ second: MemoraSpace) -> Bool {
    let firstOrder = first.sortOrder ?? Int.max
    let secondOrder = second.sortOrder ?? Int.max
    if firstOrder != secondOrder { return firstOrder < secondOrder }
    return first.name.localizedStandardCompare(second.name) == .orderedAscending
  }

  // MARK: - Mutations

  @discardableResult
  func addFolder(name: String, parentID: UUID?) -> UUID? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !trimmed.isEmpty else { return nil }
    if let parentID {
      guard space(id: parentID) != nil, folderDepth(parentID) < Self.maximumFolderDepth else { return nil }
    }
    let siblings = childFolders(of: parentID)
    let now = Date.now
    let space = MemoraSpace(
      id: UUID(),
      name: trimmed,
      symbol: "folder",
      parentFolderID: parentID,
      sortOrder: (siblings.compactMap(\.sortOrder).max() ?? -1) + 1,
      createdAt: now,
      updatedAt: now
    )
    let candidate = [space] + spaces
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return nil }
    spaces = candidate
    return space.id
  }

  /// Moves a folder under another one. A folder can never be moved into its own
  /// subtree, and the deepest child keeps the five-level limit.
  @discardableResult
  func moveFolder(_ id: UUID, to parentID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }) else { return false }
    guard FolderHierarchy.canMove(id, to: parentID, in: spaces,
                                  maximumDepth: Self.maximumFolderDepth) else { return false }
    guard spaces[index].parentFolderID != parentID else { return true }
    var candidate = spaces
    candidate[index].parentFolderID = parentID
    candidate[index].updatedAt = .now
    let siblings = candidate.filter { $0.parentFolderID == parentID && $0.id != id }
    candidate[index].sortOrder = (siblings.compactMap(\.sortOrder).max() ?? -1) + 1
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  @discardableResult
  func setFolderFavorite(_ id: UUID, isFavorite: Bool) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }),
          spaces[index].isFavorite != isFavorite else { return spaces.contains(where: { $0.id == id }) }
    var candidate = spaces
    candidate[index].isFavorite = isFavorite
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  /// Removes the folder but keeps every file. Subfolders and the files filed
  /// there move up to the deleted folder's parent; at the root they become
  /// unfiled instead, so nothing becomes unreachable.
  @discardableResult
  func deleteFolder(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let folder = space(id: id) else { return false }
    let parentID = folder.parentFolderID.flatMap { space(id: $0)?.id }
    let removedFolderIDs = descendantFolderIDs(of: id)
    var candidateSpaces = spaces.filter { $0.id != id }
    for index in candidateSpaces.indices {
      if candidateSpaces[index].parentFolderID == id {
        candidateSpaces[index].parentFolderID = parentID
      } else if let parent = candidateSpaces[index].parentFolderID, removedFolderIDs.contains(parent) {
        // Only the deleted folder is removed; deeper folders keep their shape.
        candidateSpaces[index].parentFolderID = parent
      }
    }

    var candidateMeetings = meetings
    for index in candidateMeetings.indices {
      candidateMeetings[index].removeFolderReference(id, fallback: parentID)
    }
    var candidateDocuments = documents
    for index in candidateDocuments.indices {
      candidateDocuments[index].removeFolderReference(id, fallback: parentID)
    }
    let candidateSources = projectSources.map { source -> ProjectSource in
      guard source.referencesProject(id) else { return source }
      var value = source
      value.removeFolderReference(id, fallback: parentID)
      value.updatedAt = .now
      return value
    }
    let candidateChats = projectChats.map { thread in
      guard thread.projectID == id else { return thread }
      var value = thread
      value.projectID = parentID
      value.pendingMessageID = nil
      return value
    }
    let candidateRules = autoFilingRules.filter { $0.folderID != id }

    var writes: [(key: String, data: Data)] = []
    do {
      writes = [
        (key: StorageKey.spaces, data: try RecordStore.encoded(candidateSpaces)),
        (key: StorageKey.projectSources, data: try RecordStore.encoded(candidateSources)),
        (key: StorageKey.projectChats, data: try RecordStore.encoded(candidateChats)),
        (key: StorageKey.documents, data: try RecordStore.encoded(candidateDocuments)),
        (key: StorageKey.autoFilingRules, data: try RecordStore.encoded(candidateRules))
      ]
    } catch {
      return false
    }
    guard persistBatch(meetings: candidateMeetings, { writes }) else { return false }
    projectSources = candidateSources
    Task { try? await ProjectSearchIndex.shared.remove(projectID: id) }
    for thread in projectChats where thread.projectID == id { projectChatJobs[thread.id]?.cancel() }
    projectChats = candidateChats
    spaces = candidateSpaces
    meetings = candidateMeetings
    documents = candidateDocuments
    autoFilingRules = candidateRules
    meetingSearchTexts.removeAll()
    return true
  }

  /// Moves several folders to one parent in a single stored write. Nested
  /// selections are refused rather than silently changing their shape, and a
  /// destination inside a selected subtree can never create a cycle.
  @discardableResult
  func moveFolders(_ ids: Set<UUID>, to parentID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !ids.isEmpty else { return false }
    if let parentID, ids.contains(parentID) { return false }
    guard ids.allSatisfy({ id in spaces.contains(where: { $0.id == id }) }) else { return false }
    for folder in spaces where ids.contains(folder.id) {
      let subtree = descendantFolderIDs(of: folder.id)
      if ids.contains(where: { $0 != folder.id && subtree.contains($0) }) {
        return false
      }
    }
    for id in ids {
      guard FolderHierarchy.canMove(id, to: parentID, in: spaces,
                                    maximumDepth: Self.maximumFolderDepth) else { return false }
    }
    let movedIDs = ids
    var candidate = spaces
    let moving = candidate.filter { movedIDs.contains($0.id) }
    guard moving.count == movedIDs.count else { return false }
    var nextOrder = (candidate.filter {
      $0.parentFolderID == parentID && !movedIDs.contains($0.id)
    }.compactMap(\.sortOrder).max() ?? -1) + 1
    let ordered = moving.sorted { first, second in
      let firstOrder = first.sortOrder ?? Int.max
      let secondOrder = second.sortOrder ?? Int.max
      if firstOrder != secondOrder { return firstOrder < secondOrder }
      let byName = first.name.localizedStandardCompare(second.name)
      if byName != .orderedSame { return byName == .orderedAscending }
      return first.id.uuidString < second.id.uuidString
    }
    let now = Date.now
    for folder in ordered {
      guard let index = candidate.firstIndex(where: { $0.id == folder.id }) else { return false }
      candidate[index].parentFolderID = parentID
      candidate[index].sortOrder = nextOrder
      candidate[index].updatedAt = now
      nextOrder += 1
    }
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    announce(parentID.flatMap { space(id: $0)?.name }.map { "\($0)へ移動しました" } ?? "トップレベルへ移動しました")
    return true
  }

  /// Deletes several folders (their filed records remain). Validation happens
  /// before the first write so a bad selection changes nothing.
  @discardableResult
  func deleteFolders(_ ids: Set<UUID>) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !ids.isEmpty else { return false }
    guard ids.allSatisfy({ id in spaces.contains(where: { $0.id == id }) }) else { return false }
    let ordered = ids.sorted { first, second in
      folderDepth(first) > folderDepth(second)
    }
    for id in ordered where !deleteFolder(id) { return false }
    announce("\(ordered.count)件のフォルダを削除しました。ファイルは残っています")
    return true
  }

  /// Moves a folder one place among its siblings, which is what the folder
  /// menu's 上へ / 下へ actions use. A drag reorder would be another caller of
  /// the same write.
  @discardableResult
  func moveFolderOrder(_ id: UUID, offset: Int) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let folder = space(id: id) else { return false }
    let siblings = childFolders(of: folder.parentFolderID)
    guard let index = siblings.firstIndex(where: { $0.id == id }) else { return false }
    let target = index + offset
    guard siblings.indices.contains(target) else { return false }
    var reordered = siblings
    reordered.swapAt(index, target)
    var candidate = spaces
    for (order, item) in reordered.enumerated() {
      guard let position = candidate.firstIndex(where: { $0.id == item.id }) else { continue }
      candidate[position].sortOrder = order
    }
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  /// How tall the deepest branch under a folder is, counting the folder.
  func folderSubtreeHeight(_ id: UUID) -> Int {
    FolderHierarchy.subtreeHeight(of: id, in: spaces)
  }
}
