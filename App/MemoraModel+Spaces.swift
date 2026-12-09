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
    let space = MemoraSpace(id: UUID(), name: trimmed, symbol: "folder")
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
    let space = MemoraSpace(id: UUID(), name: trimmed, symbol: "folder")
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
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }

  /// Removes a project. Its records are kept and become uncategorized.
  @discardableResult
  func deleteSpace(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), spaces.contains(where: { $0.id == id }) else { return false }
    let candidateSpaces = spaces.filter { $0.id != id }
    var candidateMeetings = meetings
    for index in candidateMeetings.indices where candidateMeetings[index].spaceID == id {
      candidateMeetings[index].spaceID = nil
      // Deleting a project returns its own recordings to the Library rather
      // than leaving them stored but unreachable.
      if candidateMeetings[index].isProjectOnlyInLibrary {
        candidateMeetings[index].libraryVisibility = .visible
      }
    }
    var candidateDocuments = documents
    for index in candidateDocuments.indices where candidateDocuments[index].spaceID == id {
      candidateDocuments[index].spaceID = nil
      if candidateDocuments[index].isProjectOnlyInLibrary {
        candidateDocuments[index].libraryVisibility = .visible
      }
    }
    let candidateSources = projectSources.map { source in
      guard source.referencesProject(id) else { return source }
      var value = source
      value.removeProjectReference(id)
      if !value.referencesAnyProject, value.isProjectOnlyInLibrary {
        value.libraryVisibility = .visible
      }
      return value
    }
    let candidateChats = projectChats.map { thread in
      var value = thread
      if value.projectID == id {
        value.projectID = nil
        value.pendingMessageID = nil
      }
      return value
    }
    guard persistBatch(meetings: candidateMeetings, {
      [
        (key: StorageKey.projectSources, data: try RecordStore.encoded(candidateSources)),
        (key: StorageKey.projectChats, data: try RecordStore.encoded(candidateChats)),
        (key: StorageKey.spaces, data: try RecordStore.encoded(candidateSpaces)),
        (key: StorageKey.documents, data: try RecordStore.encoded(candidateDocuments))
      ]
    }) else { return false }
    projectSources = candidateSources
    Task { try? await ProjectSearchIndex.shared.remove(projectID: id) }
    for thread in projectChats where thread.projectID == id { projectChatJobs[thread.id]?.cancel() }
    projectChats = candidateChats
    spaces = candidateSpaces
    meetings = candidateMeetings
    documents = candidateDocuments
    meetingSearchTexts.removeAll()
    return true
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
    guard let candidate = ProjectFiling.moving(ids, to: spaceID, meetings: meetings, spaces: spaces) else {
      persistenceFailureMessage = "移動するファイルか移動先のプロジェクトが見つかりません。選び直してください。"
      return false
    }
    guard meetings.contains(where: { ids.contains($0.id) && $0.spaceID != spaceID }) else { return true }

    let stored = persistBatch(meetings: candidate) { [] }
    guard stored else { return false }
    for id in ids { meetingSearchTexts.removeValue(forKey: id) }
    invalidateProjectEvidence(ids.map(ProjectCitation.Target.meeting) + tasks.filter { $0.meetingID.map(ids.contains) == true }.map { .task($0.id) })
    meetings = candidate
    announce(spaceID.flatMap { space(id: $0)?.name }.map { "\($0)へ移動しました" } ?? "未分類へ移動しました")
    return true
  }
}
