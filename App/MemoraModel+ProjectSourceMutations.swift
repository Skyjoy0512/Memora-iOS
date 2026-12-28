import Foundation

extension MemoraModel {
  @discardableResult
  func detachProjectSource(_ id: UUID) -> Bool {
    guard let previous = self.source(id: id) else { return false }
    var moved = previous
    moved.projectID = nil
    moved.updatedAt = .now
    guard storeProjectSource(moved) else { return false }
    scheduleSourceMoveUndo(previous: previous, message: "「\(previous.title)」を移動しました")
    return true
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
    let previous = source
    source.additionalProjectIDs = linked.isEmpty ? nil : linked
    source.updatedAt = .now
    guard storeProjectSource(source) else { return false }
    scheduleSourceMoveUndo(previous: previous, message: "「\(previous.title)」をフォルダに追加しました")
    return true
  }

  /// Moves a source so its canonical owner is the chosen folder. A move is a
  /// placement change, not an extra reference: other folder links are dropped,
  /// while the source and its files stay where they are.
  @discardableResult
  func moveProjectSource(_ id: UUID, to projectID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          projectID.map({ space(id: $0) != nil }) ?? true,
          let existing = source(id: id) else { return false }
    var moved = existing
    moved.projectID = projectID
    moved.additionalProjectIDs = nil
    if projectID == nil, moved.isProjectOnlyInLibrary {
      moved.libraryVisibility = .visible
    }
    guard moved != existing else { return true }
    moved.updatedAt = .now
    guard storeProjectSource(moved) else { return false }
    scheduleSourceMoveUndo(previous: existing, message: "「\(existing.title)」を移動しました")
    return true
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
    let previous = source
    source.removeFolderReference(projectID)
    // A project-only source let go by its last project returns to the Library
    // instead of becoming an unreachable record.
    if !source.referencesAnyProject, source.isProjectOnlyInLibrary {
      source.libraryVisibility = .visible
    }
    source.updatedAt = .now
    guard storeProjectSource(source) else { return false }
    scheduleSourceMoveUndo(previous: previous, message: "「\(previous.title)」をフォルダから外しました")
    return true
  }

  @discardableResult
  func deleteProjectSource(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = projectSources.firstIndex(where: { $0.id == id }) else { return false }
    let source = projectSources[index]
    let previousSources = projectSources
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
    let workspace = currentTeamID, generation = aiWorkspaceGeneration
    scheduleUndo(UndoAction(message: "「\(source.title)」を削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, self.isStoreWritable(),
            !self.projectSources.contains(where: { $0.id == id }) else { return false }
      var restored = self.projectSources
      restored.insert(source, at: min(index, restored.count))
      // Reconnect notes that used to link this source, without erasing later edits.
      for old in previousSources where old.id != id {
        guard old.kind == .note, (old.attachedSourceIDs ?? []).contains(id),
              let current = restored.firstIndex(where: { $0.id == old.id }) else { continue }
        var ids = restored[current].attachedSourceIDs ?? []
        if !ids.contains(id) { ids.append(id); ids.sort { lhs, rhs in
          let left = (old.attachedSourceIDs ?? []).firstIndex(of: lhs) ?? Int.max
          let right = (old.attachedSourceIDs ?? []).firstIndex(of: rhs) ?? Int.max
          return left < right
        } }
        restored[current].attachedSourceIDs = ids.isEmpty ? nil : ids
      }
      guard self.persistNow(restored, forKey: StorageKey.projectSources) else { return false }
      self.projectSources = restored
      self.invalidateProjectEvidence([.source(id)])
      self.scheduleKnowledgeExtraction(sourceID: id)
      return true
    } finalize: { [weak self] in
      guard let self else { return }
      Task { @MainActor [weak self] in
        guard let self else { return }
        await self.removeKnowledge(forSource: id)
        guard workspace == self.currentTeamID, generation == self.aiWorkspaceGeneration else { return }
        let retained = Set(self.projectSources.flatMap(\.fileReferences)).union(self.retainedOfficeFileReferences)
        await ProjectSourceFiles.shared.remove(source.fileReferences.filter { !retained.contains($0) })
      }
    })
    return true
  }

  private func scheduleSourceMoveUndo(previous: ProjectSource, message: String) {
    scheduleUndo(UndoAction(message: message) { [weak self] in
      guard let self, let current = self.source(id: previous.id) else { return false }
      if current == previous { return true }
      var restored = current
      restored.projectID = previous.projectID
      restored.additionalProjectIDs = previous.additionalProjectIDs
      restored.libraryVisibility = previous.libraryVisibility
      restored.updatedAt = .now
      guard restored != current else { return true }
      guard self.storeProjectSource(restored) else { return false }
      return true
    } finalize: {})
  }
}
