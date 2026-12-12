import Foundation

extension MemoraModel {
  @discardableResult
  func detachProjectSource(_ id: UUID) -> Bool {
    guard var source = source(id: id) else { return false }
    source.projectID = nil
    source.updatedAt = .now
    return storeProjectSource(source)
  }

  /// Adds another local project reference to an existing physical source. The
  /// canonical owner and the source's files stay unchanged.
  @discardableResult
  func linkProjectSource(_ id: UUID, to projectID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: projectID) != nil, var source = source(id: id) else { return false }
    // Repeating a link is a success without another write.
    guard !source.referencesProject(projectID) else { return true }
    var linked = source.additionalProjectIDs ?? []
    guard linked.count < 32 else { return false }
    linked.append(projectID)
    source.additionalProjectIDs = linked.isEmpty ? nil : linked
    source.updatedAt = .now
    return storeProjectSource(source)
  }

  /// Moves a source so its canonical owner is the chosen folder. A move is a
  /// placement change, not an extra reference: other folder links are dropped,
  /// while the source and its files stay where they are.
  @discardableResult
  func moveProjectSource(_ id: UUID, to projectID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          projectID.map({ space(id: $0) != nil }) ?? true,
          var source = source(id: id) else { return false }
    guard source.projectID != projectID || source.additionalProjectIDs?.isEmpty == false else { return true }
    source.projectID = projectID
    source.additionalProjectIDs = nil
    if projectID == nil, source.isProjectOnlyInLibrary {
      source.libraryVisibility = .visible
    }
    source.updatedAt = .now
    return storeProjectSource(source)
  }

  /// Removes one project reference. Removing the canonical owner promotes a
  /// linked folder, so the source never looks unfiled while it still belongs
  /// somewhere.
  @discardableResult
  func unlinkProjectSource(_ id: UUID, from projectID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: projectID) != nil, var source = source(id: id) else { return false }
    // Repeating an unlink is a success without another write.
    guard source.referencesProject(projectID) else { return true }
    source.removeFolderReference(projectID)
    // A project-only source let go by its last project returns to the Library
    // instead of becoming an unreachable record.
    if !source.referencesAnyProject, source.isProjectOnlyInLibrary {
      source.libraryVisibility = .visible
    }
    source.updatedAt = .now
    return storeProjectSource(source)
  }

  @discardableResult
  func deleteProjectSource(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), let source = source(id: id) else { return false }
    var remaining = projectSources.filter { $0.id != id }
    // Drop links to the deleted source in the same write; never delete a note
    // or an attachment that merely referenced it.
    remaining = ProjectSource.pruningAttachmentLink(id, in: remaining)
    guard persistNow(remaining, forKey: StorageKey.projectSources) else { return false }
    sourcePreparationJobs.removeValue(forKey: id)?.task.cancel()
    if let job = projectWebFetchJobs.removeValue(forKey: id) {
      job.task.cancel()
      projectSourceProcessingIDs.remove(id)
    }
    projectSources = remaining
    invalidateProjectEvidence([.source(id)])
    discardSourceExtraction(for: source)
    Task { [weak self] in await self?.removeKnowledge(forSource: id) }
    let workspace = currentTeamID, generation = aiWorkspaceGeneration
    Task {
      guard workspace == currentTeamID, generation == aiWorkspaceGeneration else { return }
      let retained = Set(projectSources.flatMap(\.fileReferences)).union(retainedOfficeFileReferences)
      await ProjectSourceFiles.shared.remove(source.fileReferences.filter { !retained.contains($0) })
    }
    return true
  }
}
