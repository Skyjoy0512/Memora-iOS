import Foundation

extension MemoraModel {
  func source(id: UUID) -> ProjectSource? { projectSourceIndex.element(id, in: projectSources) }

  @discardableResult
  func storeProjectSource(_ source: ProjectSource, presentsErrorsLocally: Bool = false, removing: [String] = []) -> Bool {
    if presentsErrorsLocally {
      return handlingPersistenceFailureLocally { commitProjectSource(source, removing: removing) }
    }
    return commitProjectSource(source, removing: removing)
  }

  private func commitProjectSource(_ source: ProjectSource, removing: [String]) -> Bool {
    // Team storage is not connected. Never write its apparent records into the
    // personal SQLite document, including after an asynchronous import returns.
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          source.projectID.map({ space(id: $0) != nil }) ?? true else { return false }
    var value = source
    // A source first stored inside a project is project-only; one captured in
    // the Library is visible there. A later membership change keeps the choice.
    if !projectSources.contains(where: { $0.id == source.id }), value.libraryVisibility == nil {
      value.libraryVisibility = value.projectID == nil ? .visible : .projectOnly
    }
    let previous = projectSources.first { $0.id == value.id }
    var candidate = projectSources
    if let index = candidate.firstIndex(where: { $0.id == value.id }) { candidate[index] = value }
    else { candidate.insert(value, at: 0) }
    let stored = removing.isEmpty
      ? persistNow(candidate, forKey: StorageKey.projectSources)
      : persistBatch({ [(key: StorageKey.projectSources, data: try JSONEncoder().encode(candidate))] }, removing: removing)
    guard stored else { return false }
    projectSources = candidate
    invalidateProjectEvidence([.source(value.id)])
    // A changed passage, fingerprint or summary changes what extraction read.
    // A folder move and a privacy edit do not, and must not re-extract.
    if let previous {
      sourceKnowledgeChanged(previous: previous, current: value)
    }
    return true
  }

  func addProjectNote(title: String, text: String, projectID: UUID?, presentsErrorsLocally: Bool = false,
                      removing: [String] = [], attachedSourceIDs: [UUID] = []) async throws -> UUID? {
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    let project = projectID.flatMap { space(id: $0) }
    guard projectID == nil || project != nil else { return nil }
    let data = try Self.encodedProjectNote(text)
    let generation = aiWorkspaceGeneration
    let name = try await ProjectSourceFiles.shared.write(data, extension: "json")
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
          aiWorkspaceGeneration == generation, projectID.flatMap({ space(id: $0) }) == project else {
      await ProjectSourceFiles.shared.remove([name]); return nil
    }
    var note = ProjectSource(projectID: projectID, kind: .note,
      title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? String(text.prefix(40)) : title)
    note.extractedTextReference = name
    note.processingStatus = .ready
    note.textCoverage = .complete
    // Only existing sources from the same save destination may be attached.
    var seen = Set<UUID>()
    let attached = attachedSourceIDs.filter { id in
      guard let candidate = source(id: id), id != note.id, seen.insert(id).inserted else { return false }
      return candidate.projectID == projectID
    }
    note.attachedSourceIDs = attached.isEmpty ? nil : Array(attached.prefix(64))
    // A committed note cannot leave behind a draft that restores as a duplicate.
    guard storeProjectSource(note, presentsErrorsLocally: presentsErrorsLocally, removing: removing) else {
      await ProjectSourceFiles.shared.remove([name]); return nil
    }
    // A note's own headings may already hold decisions or questions.
    scheduleKnowledgeExtraction(sourceID: note.id)
    return note.id
  }

  /// The linked sources that still exist, in the order they were added.
  func attachedSources(of note: ProjectSource) -> [ProjectSource] {
    (note.attachedSourceIDs ?? []).compactMap { source(id: $0) }
  }

  /// Removes only the note's link; the attached source and its files stay.
  @discardableResult
  func removeAttachedSource(_ attachmentID: UUID, fromNote noteID: UUID) -> Bool {
    guard var note = source(id: noteID), note.kind == .note,
          var ids = note.attachedSourceIDs, ids.contains(attachmentID) else { return false }
    let previousIDs = note.attachedSourceIDs
    ids.removeAll { $0 == attachmentID }
    note.attachedSourceIDs = ids.isEmpty ? nil : ids
    note.updatedAt = .now
    guard storeProjectSource(note) else { return false }
    scheduleNoteAttachmentsUndo(noteID: noteID, previousIDs: previousIDs, message: "添付を解除しました")
    return true
  }

  /// Appends existing sources from the note's own save destination. Order is the
  /// order they are chosen; duplicates and other projects are refused.
  @discardableResult
  func attachProjectSources(_ attachmentIDs: [UUID], toNote noteID: UUID) -> Bool {
    guard var note = source(id: noteID), note.kind == .note else { return false }
    var ids = note.attachedSourceIDs ?? []
    var seen = Set(ids)
    for id in attachmentIDs {
      guard id != noteID, !seen.contains(id), let candidate = source(id: id),
            candidate.projectID == note.projectID, seen.insert(id).inserted else { continue }
      ids.append(id)
    }
    // A successful operation must include every eligible selection.
    guard ids.count <= 64 else { return false }
    let previousIDs = note.attachedSourceIDs
    guard ids != (previousIDs ?? []) else { return true }
    note.attachedSourceIDs = ids.isEmpty ? nil : ids
    note.updatedAt = .now
    guard storeProjectSource(note) else { return false }
    scheduleNoteAttachmentsUndo(noteID: noteID, previousIDs: previousIDs, message: "資料を添付しました")
    return true
  }

  /// Moves one attachment by `offset` places (negative is toward the top).
  @discardableResult
  func moveAttachedSource(_ attachmentID: UUID, inNote noteID: UUID, offset: Int) -> Bool {
    guard var note = source(id: noteID), note.kind == .note,
          var ids = note.attachedSourceIDs, offset != 0,
          let index = ids.firstIndex(of: attachmentID),
          ids.indices.contains(index + offset) else { return false }
    let previousIDs = note.attachedSourceIDs
    ids.swapAt(index, index + offset)
    note.attachedSourceIDs = ids
    note.updatedAt = .now
    guard storeProjectSource(note) else { return false }
    scheduleNoteAttachmentsUndo(noteID: noteID, previousIDs: previousIDs, message: "添付の順番を変更しました")
    return true
  }

  private func scheduleNoteAttachmentsUndo(noteID: UUID, previousIDs: [UUID]?, message: String) {
    scheduleUndo(UndoAction(message: message) { [weak self] in
      guard let self, var note = self.source(id: noteID), note.kind == .note else { return false }
      if note.attachedSourceIDs == previousIDs { return true }
      note.attachedSourceIDs = previousIDs
      note.updatedAt = .now
      return self.storeProjectSource(note)
    } finalize: {})
  }

  func updateProjectNote(_ id: UUID, title: String, text: String, presentsErrorsLocally: Bool = false,
                         expectedSource: ProjectSource? = nil, removing: [String] = []) async throws -> Bool {
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
          let previous = source(id: id), previous.kind == .note,
          expectedSource.map({ $0 == previous }) ?? true,
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
    let project = previous.projectID.flatMap { space(id: $0) }
    guard previous.projectID == nil || project != nil else { return false }
    let data = try Self.encodedProjectNote(text)
    let generation = aiWorkspaceGeneration
    let name = try await ProjectSourceFiles.shared.write(data, extension: "json")
    // A matching file name alone misses privacy changes, moves, renames and
    // replacement records. A → B → A workspace switches also invalidate work.
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
          aiWorkspaceGeneration == generation, source(id: id) == previous,
          previous.projectID.flatMap({ space(id: $0) }) == project else {
      await ProjectSourceFiles.shared.remove([name]); return false
    }
    var current = previous
    current.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? String(text.prefix(40)) : title
    current.extractedTextReference = name
    current.processingStatus = .ready
    current.textCoverage = .complete
    current.errorInformation = nil
    current.updatedAt = .now
    guard storeProjectSource(current, presentsErrorsLocally: presentsErrorsLocally, removing: removing) else {
      await ProjectSourceFiles.shared.remove([name]); return false
    }
    if let old = previous.extractedTextReference, !projectSources.contains(where: { $0.fileReferences.contains(old) }) {
      await ProjectSourceFiles.shared.remove([old])
    }
    return true
  }

  private static func encodedProjectNote(_ text: String) throws -> Data {
    guard text.utf8.count <= 512 * 1024 else { throw ProjectSourceFiles.Failure.noteTooLarge }
    let data = try JSONEncoder().encode([ProjectSourceText(text: text)])
    // JSON escaping can exceed the reader's limit even when the raw text fits.
    guard data.count <= min(ProjectSourceTextReader.maximumBytes, 2 * 1024 * 1024) else { throw ProjectSourceFiles.Failure.noteEncodingTooLarge }
    return data
  }
}
