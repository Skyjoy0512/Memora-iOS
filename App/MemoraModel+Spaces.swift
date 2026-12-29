import Foundation

extension MemoraModel {
  func presentProjectCreation() {
    isFileCreationPresented = true
  }

  var visibleProjectID: UUID? {
    let path = activeNavigationPath
    let id: UUID?
    if case .projectSource(let sourceID) = path.last {
      id = sourceProjectID(sourceID, in: path)
    } else if case .projectPDF(let sourceID, _) = path.last {
      id = sourceProjectID(sourceID, in: path)
    } else if case .projectChat(let chatID) = path.last {
      id = projectChat(id: chatID)?.projectID
    } else {
      id = RootNavigation.projectID(in: path)
    }
    return ProjectFiling.existingProject(id, in: spaces)
  }

  /// A source may be referenced by more projects than its canonical owner. Use
  /// the nearest project route above it only while that project still exists
  /// and the source still references it; otherwise keep the canonical owner.
  private func sourceProjectID(_ sourceID: UUID, in path: [LibraryRoute]) -> UUID? {
    guard let source = source(id: sourceID) else { return nil }
    for route in path.dropLast().reversed() {
      guard let projectID = RootNavigation.projectID(in: [route]) else { continue }
      guard space(id: projectID) != nil, source.referencesProject(projectID) else {
        return source.projectID
      }
      return projectID
    }
    return source.projectID
  }

  var recentProjects: [MemoraSpace] {
    let byID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    return recentProjectIDs.compactMap { byID[$0] }
  }

  func noteProjectUsed(_ id: UUID) {
    guard space(id: id) != nil else { return }
    let updated = Array(([id] + recentProjectIDs.filter { $0 != id }).prefix(8))
    guard updated != recentProjectIDs else { return }
    recentProjectIDs = updated
    UserDefaults.standard.set(updated.map(\.uuidString), forKey: "memora.projects.recentIDs")
  }

  /// Returns the new project's id so the caller can open it.
  @discardableResult
  func addSpace(name: String) -> UUID? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !trimmed.isEmpty else { return nil }
    let now = Date.now
    let space = MemoraSpace(id: UUID(), name: trimmed, symbol: FolderIcon.folder.rawValue,
                            createdAt: now, updatedAt: now,
                            tone: FolderToneAssigner.next(among: spaces).rawValue)
    let candidate = [space] + spaces
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return nil }
    spaces = candidate
    return space.id
  }

  /// Creates a project and links an existing Library source in one commit, so
  /// a failure cannot leave either half saved.
  @discardableResult
  func createProjectAndLinkSource(name: String, sourceID: UUID) -> UUID? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !trimmed.isEmpty,
          var source = source(id: sourceID) else { return nil }
    let now = Date.now
    let space = MemoraSpace(id: UUID(), name: trimmed, symbol: FolderIcon.folder.rawValue,
                            createdAt: now, updatedAt: now,
                            tone: FolderToneAssigner.next(among: spaces).rawValue)
    var linked = source.additionalProjectIDs ?? []
    guard linked.count < 32 else { return nil }
    linked.append(space.id)
    source.additionalProjectIDs = linked
    source.updatedAt = .now
    let candidateSpaces = [space] + spaces
    var candidateSources = projectSources
    if let index = candidateSources.firstIndex(where: { $0.id == source.id }) {
      candidateSources[index] = source
    } else {
      candidateSources.insert(source, at: 0)
    }
    guard persistBatch({ [
      (key: StorageKey.spaces, data: try RecordStore.encoded(candidateSpaces)),
      (key: StorageKey.projectSources, data: try RecordStore.encoded(candidateSources))
    ] }) else { return nil }
    spaces = candidateSpaces
    projectSources = candidateSources
    invalidateProjectEvidence([.source(source.id)])
    return space.id
  }

  @discardableResult
  func renameSpace(_ id: UUID, name: String) -> Bool {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), !trimmed.isEmpty,
          let index = spaces.firstIndex(where: { $0.id == id }) else { return false }
    var candidate = spaces
    candidate[index].name = trimmed
    candidate[index].updatedAt = .now
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  /// Removes a folder. Every file it held stays: direct files move to the
  /// parent folder, or become unfiled at the root, and subfolders move up too.
  @discardableResult
  func deleteSpace(_ id: UUID) -> Bool {
    deleteFolder(id)
  }

  /// Files a record under a project, or takes it out of every project.
  @discardableResult
  func setSpace(_ spaceID: UUID?, forMeeting meetingID: UUID) -> Bool {
    moveMeetings([meetingID], to: spaceID)
  }

  /// Files several records under one project, or under none, in a single write.
  @discardableResult
  func moveMeetings(_ ids: Set<UUID>, to spaceID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    let originals = Dictionary(uniqueKeysWithValues: meetings.map { ($0.id, $0) })
    guard var candidate = ProjectFiling.moving(ids, to: spaceID, meetings: meetings, spaces: spaces) else {
      persistenceFailureMessage = "移動するファイルか移動先のフォルダが見つかりません。選び直してください。"
      return false
    }
    let changedIDs = Set(ids.filter { id in
      guard let original = originals[id],
            let moved = candidate.first(where: { $0.id == id }) else { return false }
      return moved != original
    })
    guard !changedIDs.isEmpty else { return true }

    let now = Date.now
    for index in candidate.indices where changedIDs.contains(candidate[index].id) {
      candidate[index].updatedAt = now
    }
    let changedOriginals = changedIDs.compactMap { originals[$0] }
    let stored = persistBatch(meetings: candidate) { [] }
    guard stored else { return false }
    for id in changedIDs { meetingSearchTexts.removeValue(forKey: id) }
    invalidateProjectEvidence(changedIDs.map(ProjectCitation.Target.meeting)
      + tasks.filter { $0.meetingID.map(changedIDs.contains) == true }.map { .task($0.id) })
    meetings = candidate
    if let spaceID, ids.count == 1, let id = ids.first, originals[id]?.spaceID != spaceID {
      prepareAutoFilingOffer(meetingID: id, folderID: spaceID)
    }
    announce(spaceID.flatMap { space(id: $0)?.name }.map { "\($0)へ移動しました" } ?? "未分類へ移動しました")
    let message: String
    if changedIDs.count == 1, let title = changedOriginals.first?.displayTitle {
      message = "「\(title)」を移動しました"
    } else {
      message = "\(changedIDs.count)件を移動しました"
    }
    scheduleUndo(UndoAction(message: message) { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, self.isStoreWritable() else { return false }
      var restored = self.meetings
      for old in changedOriginals {
        guard let index = restored.firstIndex(where: { $0.id == old.id }) else { continue }
        restored[index].spaceID = old.spaceID
        restored[index].additionalSpaceIDs = old.additionalSpaceIDs
        restored[index].libraryVisibility = old.libraryVisibility
        restored[index].updatedAt = .now
      }
      guard self.persistBatch(meetings: restored, { [] }) else { return false }
      self.meetings = restored
      for old in changedOriginals { self.meetingSearchTexts.removeValue(forKey: old.id) }
      self.invalidateProjectEvidence(changedOriginals.map { .meeting($0.id) })
      return true
    } finalize: {})
    return true
  }
}
