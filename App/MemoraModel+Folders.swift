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
    if let cached = folderSummaryCache {
      access(keyPath: \.spaces)
      access(keyPath: \.meetings)
      access(keyPath: \.documents)
      access(keyPath: \.projectSources)
      return cached
    }
    var index = FolderSummaryIndex()
    let validFolderIDs = Set(spaces.map(\.id))
    for space in spaces {
      index.register(space.id, activity: space.updatedAt ?? space.createdAt)
      if let parentID = space.parentFolderID {
        index.register(parentID)
        index.addChildFolder(to: parentID)
      }
    }
    for meeting in meetings {
      index.recordEntryCount(folderIDs: meeting.folderIDs, validFolderIDs: validFolderIDs)
      let date = meeting.contentUpdatedAt
      for folderID in meeting.folderIDs {
        index.recordMeeting(folderID, date: date)
      }
    }
    for document in documents {
      index.recordEntryCount(folderIDs: document.folderIDs, validFolderIDs: validFolderIDs)
      for folderID in document.folderIDs {
        index.recordDocument(folderID, date: document.updatedAt)
      }
    }
    for source in projectSources {
      index.recordEntryCount(folderIDs: source.folderIDs, validFolderIDs: validFolderIDs)
      for folderID in source.folderIDs {
        index.recordSource(folderID, date: source.updatedAt)
      }
    }
    index.propagateDescendantActivity(spaces: spaces)
    folderSummaryCache = index
    return index
  }

  /// Counts usable evidence in one folder's AI scope by item ID, so a record
  /// filed in both parent and child is never counted twice. The cache key
  /// separates workspace, generation and cloud/local eligibility, and data
  /// observers clear it whenever records or folders change.
  func folderChatScopeCounts(
    for spaceID: UUID,
    cloud: Bool,
    now: Date = .now,
    calendar: Calendar = .current
  ) -> FolderChatScopeCounts {
    guard space(id: spaceID) != nil else { return FolderChatScopeCounts() }
    let key = FolderChatScopeCacheKey(
      folderID: spaceID,
      workspaceID: currentTeamID,
      generation: aiWorkspaceGeneration,
      cloud: cloud,
      knowledgeRevision: knowledgeContentRevision,
      startOfDay: calendar.startOfDay(for: now),
      timeZoneID: calendar.timeZone.identifier
    )
    if let cached = folderChatScopeCache[key] {
      access(keyPath: \.meetings)
      access(keyPath: \.projectSources)
      access(keyPath: \.documents)
      access(keyPath: \.tasks)
      access(keyPath: \.spaces)
      access(keyPath: \.knowledgeItems)
      access(keyPath: \.knowledgeEvidence)
      access(keyPath: \.knowledgeEvents)
      return cached
    }
    let cacheable = currentTeamID == nil && !isRestoring && !isStoreProtected
    let scope = aiEvidenceFolderIDs(for: spaceID)
    var counts = FolderChatScopeCounts()

    var scopedMeetingIDs: Set<UUID> = []
    var meetingIDs: Set<UUID> = []
    for record in meetings where record.folderIDs.contains(where: scope.contains) {
      guard projectEvidenceAllowed(.meeting(record.id), projectID: spaceID, cloud: cloud) else { continue }
      scopedMeetingIDs.insert(record.id)
      if Self.hasUsableChatContent(record) { meetingIDs.insert(record.id) }
    }
    counts.meetingCount = meetingIDs.count

    var sourceIDs: Set<UUID> = []
    for source in projectSources
    where source.folderIDs.contains(where: scope.contains) && source.canProvideText {
      guard projectEvidenceAllowed(.source(source.id), projectID: spaceID, cloud: cloud) else { continue }
      sourceIDs.insert(source.id)
    }
    counts.sourceCount = sourceIDs.count

    var documentIDs: Set<UUID> = []
    if !cloud {
      for document in documents
      where document.folderIDs.contains(where: scope.contains) && Self.hasUsableChatContent(document) {
        guard projectEvidenceAllowed(.document(document.id), projectID: spaceID, cloud: cloud) else { continue }
        documentIDs.insert(document.id)
      }
    }
    counts.documentCount = documentIDs.count

    var openTaskIDs: Set<UUID> = []
    var overdueTaskIDs: Set<UUID> = []
    let startOfToday = calendar.startOfDay(for: now)
    for task in tasks where !task.isCompleted {
      guard let meetingID = task.meetingID, scopedMeetingIDs.contains(meetingID),
            projectEvidenceAllowed(.task(task.id), projectID: spaceID, cloud: cloud) else { continue }
      guard openTaskIDs.insert(task.id).inserted else { continue }
      if let dueDate = task.dueDate, dueDate < startOfToday {
        overdueTaskIDs.insert(task.id)
      }
    }
    counts.openTaskCount = openTaskIDs.count
    counts.overdueTaskCount = overdueTaskIDs.count
    let projection = knowledgeProjection(forFolder: spaceID)
    counts.decisionCount = projection.decisionCount
    counts.openQuestionCount = projection.openQuestionCount

    if cacheable {
      if folderChatScopeCache.count >= 128, folderChatScopeCache[key] == nil {
        folderChatScopeCache.removeAll(keepingCapacity: true)
      }
      folderChatScopeCache[key] = counts
    }
    return counts
  }

  private static func hasUsableChatContent(_ document: MemoraDocument) -> Bool {
    switch document.kind {
    case .document: !document.markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .slides: !document.slides.isEmpty
    }
  }

  private static func hasUsableChatContent(_ meeting: Meeting) -> Bool {
    if !meeting.transcript.isEmpty || !meeting.summaryKnowledgeText.isEmpty { return true }
    guard !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
    switch meeting.status {
    case .failed, .importing, .transcribing, .waitingForTranscription:
      return false
    default:
      return true
    }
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
    access(keyPath: \.spaces)
    if folderChildrenCache == nil {
      var grouped: [UUID?: [MemoraSpace]] = [:]
      for space in spaces where space.archivedAt == nil {
        grouped[space.parentFolderID, default: []].append(space)
      }
      for key in grouped.keys {
        grouped[key]?.sort { first, second in
          let firstPinned = first.pinnedAt != nil
          let secondPinned = second.pinnedAt != nil
          if firstPinned != secondPinned { return firstPinned }
          return FolderSorting.manualOrder(first, second)
        }
      }
      folderChildrenCache = grouped
    }
    return folderChildrenCache?[parentID] ?? []
  }

  func archivedFolders() -> [MemoraSpace] {
    spaces.filter { $0.archivedAt != nil }.sorted(by: folderOrder)
  }

  /// Root is 1. A folder whose parent is gone is treated as a root.
  func folderDepth(_ id: UUID) -> Int {
    access(keyPath: \.spaces)
    if folderDepthCache == nil {
      let byID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
      var depths: [UUID: Int] = [:]
      depths.reserveCapacity(spaces.count)
      for space in spaces {
        var depth = 1
        var seen: Set<UUID> = [space.id]
        var current = space.parentFolderID
        while let parent = current, seen.insert(parent).inserted, let folder = byID[parent] {
          depth += 1
          current = folder.parentFolderID
        }
        depths[space.id] = depth
      }
      folderDepthCache = depths
    }
    return folderDepthCache?[id] ?? 1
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
    access(keyPath: \.spaces)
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

  /// Refreshes the once-per-change folder index. The access calls on a cache
  /// hit keep SwiftUI observing every input that would invalidate it.
  private func folderEntryIndex() -> FolderEntryIndex {
    access(keyPath: \.meetings)
    access(keyPath: \.projectSources)
    access(keyPath: \.documents)
    access(keyPath: \.spaces)
    if let cached = folderEntryIndexCache { return cached }
    let startedAt = Date()
    let validFolderIDs = Set(spaces.map(\.id))
    var all: [LibraryEntryRef] = []
    var unfiled: [LibraryEntryRef] = []
    var directByFolder: [UUID: [LibraryEntryRef]] = [:]
    all.reserveCapacity(meetings.count + projectSources.count + documents.count)
    func register(_ ref: LibraryEntryRef, folderIDs: [UUID]) {
      all.append(ref)
      var seen: Set<UUID> = []
      for folderID in folderIDs where seen.insert(folderID).inserted {
        directByFolder[folderID, default: []].append(ref)
      }
      if folderIDs.allSatisfy({ !validFolderIDs.contains($0) }) {
        unfiled.append(ref)
      }
    }
    for meeting in meetings {
      let ref = LibraryEntryRef(kind: .meeting, id: meeting.id, date: meeting.createdAt)
      register(ref, folderIDs: meeting.folderIDs)
    }
    for source in projectSources {
      let ref = LibraryEntryRef(kind: .source, id: source.id, date: source.createdAt)
      register(ref, folderIDs: source.folderIDs)
    }
    for document in documents {
      let ref = LibraryEntryRef(kind: .document, id: document.id, date: document.updatedAt)
      register(ref, folderIDs: document.folderIDs)
    }
    all.sort(by: LibraryEntryRef.newestFirst)
    unfiled.sort(by: LibraryEntryRef.newestFirst)
    for key in directByFolder.keys {
      directByFolder[key]?.sort(by: LibraryEntryRef.newestFirst)
    }
    let index = FolderEntryIndex(all: all, unfiled: unfiled, directByFolder: directByFolder)
    folderEntryIndexCache = index
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "一覧（フォルダ索引生成）",
      milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
      count: all.count
    )
    #endif
    return index
  }

  private func folderTreeEntryRefs(_ folderID: UUID) -> [LibraryEntryRef] {
    let index = folderEntryIndex()
    if let cached = folderEntryTreeCache[folderID] { return cached }
    let subtree = descendantFolderIDs(of: folderID)
    var seen: Set<LibraryEntryRef> = []
    var refs: [LibraryEntryRef] = []
    for id in subtree {
      for ref in index.directByFolder[id] ?? [] where seen.insert(ref).inserted {
        refs.append(ref)
      }
    }
    refs.sort(by: LibraryEntryRef.newestFirst)
    if folderEntryTreeCache.count >= 128 { folderEntryTreeCache.removeAll(keepingCapacity: true) }
    folderEntryTreeCache[folderID] = refs
    return refs
  }

  private func entries(from refs: [LibraryEntryRef]) -> [LibraryEntry] {
    refs.compactMap { libraryEntry(for: $0) }
  }

  /// Everything filed directly in one folder, newest first.
  func entries(inFolder folderID: UUID) -> [LibraryEntry] {
    entries(from: folderEntryIndex().directByFolder[folderID] ?? [])
  }

  /// Everything filed in a folder or any folder below it. The AI uses this
  /// range; the folder screen shows direct children as subfolder rows.
  func entries(inFolderTree folderID: UUID) -> [LibraryEntry] {
    entries(from: folderTreeEntryRefs(folderID))
  }

  /// Entries that are in no folder at all, including references to folders
  /// that no longer exist.
  func unfiledEntries() -> [LibraryEntry] {
    entries(from: folderEntryIndex().unfiled)
  }

  func allLibraryEntries() -> [LibraryEntry] {
    entries(from: folderEntryIndex().all)
  }

  /// Search over titles and locally stored preview text. Bodies with their own
  /// index (PDF, web, YouTube, photo OCR) are added by the caller with the
  /// existing asynchronous searches. Kept for host/regression callers; the
  /// screens use the off-main snapshot matcher instead.
  func libraryEntries(matching query: String) -> [LibraryEntry] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    let candidates = librarySearchCandidates().filter {
      CollectionSearch.matches(trimmed, fields: [$0.text])
    }
    let ordered = candidates.map(\.ref).sorted(by: LibraryEntryRef.newestFirst)
    return entries(from: ordered)
  }

  private func folderOrder(_ first: MemoraSpace, _ second: MemoraSpace) -> Bool {
    let firstOrder = first.sortOrder ?? Int.max
    let secondOrder = second.sortOrder ?? Int.max
    if firstOrder != secondOrder { return firstOrder < secondOrder }
    return first.name.localizedStandardCompare(second.name) == .orderedAscending
  }

  // MARK: - Mutations

  @discardableResult
  func addFolder(name: String, parentID: UUID?, symbol: String = FolderIcon.folder.rawValue) -> UUID? {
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
      symbol: symbol,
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
    let previous = spaces[index]
    var candidate = spaces
    candidate[index].parentFolderID = parentID
    candidate[index].updatedAt = .now
    let siblings = candidate.filter { $0.parentFolderID == parentID && $0.id != id }
    candidate[index].sortOrder = (siblings.compactMap(\.sortOrder).max() ?? -1) + 1
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    scheduleUndo(UndoAction(message: "「\(previous.name)」を移動しました") { [weak self] in
      self?.restoreSpaces([previous]) ?? false
    } finalize: {})
    return true
  }

  @discardableResult
  func setFolderSymbol(_ id: UUID, symbol: String) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }),
          spaces[index].symbol != symbol else { return spaces.contains(where: { $0.id == id }) }
    var candidate = spaces
    candidate[index].symbol = symbol
    candidate[index].updatedAt = .now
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
    performFolderDeletion([id], announceResult: false)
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
    let previous = moving
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    announce(parentID.flatMap { space(id: $0)?.name }.map { "\($0)へ移動しました" } ?? "トップレベルへ移動しました")
    scheduleUndo(UndoAction(message: movedIDs.count == 1 ? "「\(moving[0].name)」を移動しました" : "\(movedIDs.count)件のフォルダを移動しました") { [weak self] in
      self?.restoreSpaces(previous) ?? false
    } finalize: {})
    return true
  }

  /// Deletes several folders atomically. Every target is validated and the
  /// complete post-delete state is built before one stored transaction; a
  /// failure leaves folders, records, chats, rules and indexes untouched.
  @discardableResult
  func deleteFolders(_ ids: Set<UUID>) -> Bool {
    performFolderDeletion(ids, announceResult: true)
  }

  private func performFolderDeletion(_ ids: Set<UUID>, announceResult: Bool) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !ids.isEmpty,
          let plan = FolderDeletionPlan(ids: ids, spaces: spaces) else { return false }
    let undoSpaces = spaces
    let undoMeetings = meetings
    let undoDocuments = documents
    let undoSources = projectSources
    let undoChats = projectChats
    let undoRules = autoFilingRules
    let undoDraft = recordingDraft
    let undoRecent = recentProjectIDs
    let undoOffer = pendingAutoFilingOffer
    let undoOnlineSpace = onlineMeetingCaptureSpaceID
    let undoSourceAdd = sourceAddProjectID
    let undoRecordSpace = recordingSpaceID
    let singleName = ids.count == 1 ? ids.first.flatMap { space(id: $0)?.name } : nil
    let startedAt = Date()
    #if canImport(UIKit)
    defer {
      PerformanceLog.shared.record(
        "削除（フォルダ削除）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: ids.count
      )
    }
    #endif
    let now = Date.now
    let removedFolderIDs = plan.removedIDs

    var changedMeetingIDs: Set<UUID> = []
    var candidateMeetings = meetings
    for index in candidateMeetings.indices {
      let removedReferences = candidateMeetings[index].folderIDs.filter(removedFolderIDs.contains)
      guard !removedReferences.isEmpty else { continue }
      var value = candidateMeetings[index]
      for folderID in removedReferences {
        value.removeFolderReference(folderID, fallback: plan.fallback(for: folderID))
      }
      value.updatedAt = now
      candidateMeetings[index] = value
      changedMeetingIDs.insert(value.id)
    }

    var changedDocumentIDs: Set<UUID> = []
    var candidateDocuments = documents
    for index in candidateDocuments.indices {
      let removedReferences = candidateDocuments[index].folderIDs.filter(removedFolderIDs.contains)
      guard !removedReferences.isEmpty else { continue }
      var value = candidateDocuments[index]
      for folderID in removedReferences {
        value.removeFolderReference(folderID, fallback: plan.fallback(for: folderID))
      }
      value.updatedAt = now
      candidateDocuments[index] = value
      changedDocumentIDs.insert(value.id)
    }

    var changedSourceIDs: Set<UUID> = []
    var candidateSources = projectSources
    for index in candidateSources.indices {
      let removedReferences = candidateSources[index].folderIDs.filter(removedFolderIDs.contains)
      guard !removedReferences.isEmpty else { continue }
      var value = candidateSources[index]
      for folderID in removedReferences {
        value.removeFolderReference(folderID, fallback: plan.fallback(for: folderID))
      }
      value.updatedAt = now
      candidateSources[index] = value
      changedSourceIDs.insert(value.id)
    }

    var movedChats: [ProjectChatThread] = []
    var candidateChats = projectChats
    for index in candidateChats.indices {
      guard let projectID = candidateChats[index].projectID,
            removedFolderIDs.contains(projectID) else { continue }
      movedChats.append(candidateChats[index])
      candidateChats[index].projectID = plan.fallback(for: projectID)
      if candidateChats[index].pendingMessageID != nil {
        candidateChats[index].pendingMessageID = nil
        candidateChats[index].lastFailure = "フォルダを削除したため、回答を停止しました。必要な場合は、もう一度送信してください。"
      }
    }
    let candidateRules = autoFilingRules.filter { !removedFolderIDs.contains($0.folderID) }
    var updatedDraft: RecordingDraft?
    if var draft = recordingDraft, let draftSpaceID = draft.spaceID,
       removedFolderIDs.contains(draftSpaceID) {
      draft.spaceID = plan.fallback(for: draftSpaceID)
      updatedDraft = draft
    }

    let documentsChanged = !changedDocumentIDs.isEmpty
    let sourcesChanged = !changedSourceIDs.isEmpty
    let chatsChanged = !movedChats.isEmpty
    let rulesChanged = candidateRules != autoFilingRules
    let writes: [(key: String, data: Data)]
    do {
      let encodedStartedAt = Date()
      var batch: [(key: String, data: Data)] = [
        (key: StorageKey.spaces, data: try RecordStore.encoded(plan.remainingSpaces))
      ]
      // Encode and write only collections that actually changed; deleting an
      // empty folder is one folder document, still in the same transaction
      // as any related files, chats, rules or draft when those do change.
      if sourcesChanged {
        batch.append((key: StorageKey.projectSources, data: try RecordStore.encoded(candidateSources)))
      }
      if chatsChanged {
        batch.append((key: StorageKey.projectChats, data: try RecordStore.encoded(candidateChats)))
      }
      if documentsChanged {
        batch.append((key: StorageKey.documents, data: try RecordStore.encoded(candidateDocuments)))
      }
      if rulesChanged {
        batch.append((key: StorageKey.autoFilingRules, data: try RecordStore.encoded(candidateRules)))
      }
      #if canImport(UIKit)
      PerformanceLog.shared.record(
        "削除（フォルダ削除・JSON変換）",
        milliseconds: Date.now.timeIntervalSince(encodedStartedAt) * 1_000,
        count: batch.count
      )
      #endif
      writes = batch
    } catch {
      return false
    }
    let changedMeetings = !changedMeetingIDs.isEmpty ? candidateMeetings : nil
    guard persistBatch(meetings: changedMeetings, timingLabel: "削除（フォルダ削除）", { writes }) else { return false }

    for chat in movedChats {
      projectChatJobs[chat.id]?.cancel()
      if let requestID = projectChatRequestIDs[chat.id] {
        finishProjectChatExecution(chat.id, requestID: requestID)
      } else {
        projectChatBusyIDs.remove(chat.id)
        projectChatStages.removeValue(forKey: chat.id)
        projectChatPartialAnswers.removeValue(forKey: chat.id)
        projectChatJobs.removeValue(forKey: chat.id)
      }
    }
    let remainingRecent = recentProjectIDs.filter { !removedFolderIDs.contains($0) }
    if remainingRecent != recentProjectIDs {
      recentProjectIDs = remainingRecent
      UserDefaults.standard.set(remainingRecent.map(\.uuidString), forKey: "memora.projects.recentIDs")
    }
    if sourcesChanged { projectSources = candidateSources }
    if chatsChanged { projectChats = candidateChats }
    spaces = plan.remainingSpaces
    if changedMeetings != nil { meetings = candidateMeetings }
    if documentsChanged { documents = candidateDocuments }
    if rulesChanged { autoFilingRules = candidateRules }
    for id in changedMeetingIDs {
      meetingSearchTexts.removeValue(forKey: id)
    }
    for id in removedFolderIDs {
      Task { try? await ProjectSearchIndex.shared.remove(projectID: id) }
    }
    if !changedMeetingIDs.isEmpty || !changedDocumentIDs.isEmpty || !changedSourceIDs.isEmpty {
      invalidateProjectEvidence(changedMeetingIDs.map(ProjectCitation.Target.meeting)
        + changedDocumentIDs.map(ProjectCitation.Target.document)
        + changedSourceIDs.map(ProjectCitation.Target.source))
    }
    if let offer = pendingAutoFilingOffer, removedFolderIDs.contains(offer.folderID) {
      pendingAutoFilingOffer = nil
    }
    if let captureID = onlineMeetingCaptureSpaceID, removedFolderIDs.contains(captureID) {
      onlineMeetingCaptureSpaceID = plan.fallback(for: captureID)
    }
    if let addID = sourceAddProjectID, removedFolderIDs.contains(addID) {
      sourceAddProjectID = plan.fallback(for: addID)
    }
    if let captureID = recordingSpaceID, removedFolderIDs.contains(captureID) {
      recordingSpaceID = plan.fallback(for: captureID)
    }
    if let updatedDraft {
      // The folder delete has landed; move the separate recovery draft with it.
      // A failed checkpoint keeps the newer in-memory draft for the next save.
      if persistRecordingDraftNow(updatedDraft) { recordingDraft = updatedDraft }
    }
    if announceResult {
      announce("\(removedFolderIDs.count)件のフォルダを削除しました。ファイルは残っています")
    }
    scheduleUndo(UndoAction(message: singleName.map { "「\($0)」を削除しました" } ?? "\(removedFolderIDs.count)件のフォルダを削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, self.isStoreWritable(),
            removedFolderIDs.allSatisfy({ id in !self.spaces.contains(where: { $0.id == id }) }) else { return false }
      let writes: [(key: String, data: Data)]
      do {
        writes = [
          (key: StorageKey.spaces, data: try RecordStore.encoded(undoSpaces)),
          (key: StorageKey.projectSources, data: try RecordStore.encoded(undoSources)),
          (key: StorageKey.projectChats, data: try RecordStore.encoded(undoChats)),
          (key: StorageKey.documents, data: try RecordStore.encoded(undoDocuments)),
          (key: StorageKey.autoFilingRules, data: try RecordStore.encoded(undoRules))
        ]
      } catch { return false }
      guard self.persistBatch(meetings: undoMeetings, { writes }) else { return false }
      self.spaces = undoSpaces
      self.meetings = undoMeetings
      self.documents = undoDocuments
      self.projectSources = undoSources
      self.projectChats = undoChats
      self.autoFilingRules = undoRules
      self.recentProjectIDs = undoRecent
      UserDefaults.standard.set(undoRecent.map(\.uuidString), forKey: "memora.projects.recentIDs")
      self.pendingAutoFilingOffer = undoOffer
      self.onlineMeetingCaptureSpaceID = undoOnlineSpace
      self.sourceAddProjectID = undoSourceAdd
      self.recordingSpaceID = undoRecordSpace
      if let undoDraft, self.persistRecordingDraftNow(undoDraft) { self.recordingDraft = undoDraft }
      self.invalidateProjectEvidence(undoMeetings.map { .meeting($0.id) }
        + undoDocuments.map { .document($0.id) } + undoSources.map { .source($0.id) })
      return true
    } finalize: {})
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
    var group = FolderSorting.manualGroup(for: folder, in: siblings)
    guard let index = group.firstIndex(where: { $0.id == id }) else { return false }
    let target = index + offset
    guard target != index, group.indices.contains(target) else { return false }
    group.swapAt(index, target)
    let pinned = folder.pinnedAt != nil
    let pinnedGroup = pinned ? group : siblings.filter { $0.pinnedAt != nil }
    let normalGroup = pinned ? siblings.filter { $0.pinnedAt == nil } : group
    let ordered = pinnedGroup + normalGroup
    let previous = ordered.compactMap { item in spaces.first { $0.id == item.id } }
    var candidate = spaces
    for (order, item) in ordered.enumerated() {
      guard let position = candidate.firstIndex(where: { $0.id == item.id }) else { continue }
      candidate[position].sortOrder = order
    }
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    scheduleUndo(UndoAction(message: "並び順を変更しました") { [weak self] in
      self?.restoreSpaces(previous) ?? false
    } finalize: {})
    return true
  }

  /// Restores the placement fields of moved folders without touching unrelated folders.
  @discardableResult
  func restoreSpaces(_ previous: [MemoraSpace]) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !previous.isEmpty else { return false }
    var restored = spaces
    for old in previous {
      if let index = restored.firstIndex(where: { $0.id == old.id }) {
        restored[index].parentFolderID = old.parentFolderID
        restored[index].sortOrder = old.sortOrder
        restored[index].updatedAt = .now
      }
    }
    guard restored != spaces, persistNow(restored, forKey: StorageKey.spaces) else { return restored == spaces }
    spaces = restored
    return true
  }

  /// How tall the deepest branch under a folder is, counting the folder.
  func folderSubtreeHeight(_ id: UUID) -> Int {
    FolderHierarchy.subtreeHeight(of: id, in: spaces)
  }
}
