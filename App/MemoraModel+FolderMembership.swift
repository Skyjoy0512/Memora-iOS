import Foundation

extension MemoraModel {
  /// Adds a folder reference without moving the original. The item stays in the
  /// folder it came from, and no audio, page body or file is copied.
  @discardableResult
  func linkMeeting(_ id: UUID, toFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: folderID) != nil,
          let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
    if meetings[index].referencesFolder(folderID) { return true }
    let previous = meetings[index]
    var candidate = meetings
    if candidate[index].spaceID == nil {
      candidate[index].spaceID = folderID
    } else {
      var references = candidate[index].additionalSpaceIDs ?? []
      guard references.count < 32 else { return false }
      references.append(folderID)
      candidate[index].additionalSpaceIDs = references
    }
    candidate[index].updatedAt = .now
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    invalidateProjectEvidence([.meeting(id)])
    prepareAutoFilingOffer(meetingID: id, folderID: folderID)
    announce("\(space(id: folderID)?.name ?? "フォルダ")に追加しました")
    scheduleUndo(UndoAction(message: "\(space(id: folderID)?.name ?? "フォルダ")に追加しました") { [weak self] in
      self?.restoreFolderFiling(meetings: [previous], documents: [], sources: []) ?? false
    } finalize: {})
    return true
  }

  /// Removes one folder's reference only. The record, its audio and its other
  /// folders stay as they are; removing the main folder promotes another
  /// reference, or leaves the record unfiled.
  @discardableResult
  func unlinkMeeting(_ id: UUID, fromFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
    guard meetings[index].referencesFolder(folderID) else { return true }
    let previous = meetings[index]
    var candidate = meetings
    candidate[index].removeFolderMembership(folderID)
    candidate[index].updatedAt = .now
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    invalidateProjectEvidence([.meeting(id)])
    announce("フォルダから外しました。ファイルは削除していません")
    scheduleUndo(UndoAction(message: "フォルダから外しました") { [weak self] in
      self?.restoreFolderFiling(meetings: [previous], documents: [], sources: []) ?? false
    } finalize: {})
    return true
  }

  @discardableResult
  func linkDocument(_ id: UUID, toFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: folderID) != nil,
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    if documents[index].referencesFolder(folderID) { return true }
    let previous = documents[index]
    var candidate = documents
    if candidate[index].spaceID == nil {
      candidate[index].spaceID = folderID
    } else {
      var references = candidate[index].additionalSpaceIDs ?? []
      guard references.count < 32 else { return false }
      references.append(folderID)
      candidate[index].additionalSpaceIDs = references
    }
    candidate[index].updatedAt = .now
    let stored = persistBatch { [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] }
    guard stored else { return false }
    documents = candidate
    invalidateProjectEvidence([.document(id)])
    announce("\(space(id: folderID)?.name ?? "フォルダ")に追加しました")
    scheduleUndo(UndoAction(message: "\(space(id: folderID)?.name ?? "フォルダ")に追加しました") { [weak self] in
      self?.restoreFolderFiling(meetings: [], documents: [previous], sources: []) ?? false
    } finalize: {})
    return true
  }

  @discardableResult
  func unlinkDocument(_ id: UUID, fromFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    guard documents[index].referencesFolder(folderID) else { return true }
    let previous = documents[index]
    var candidate = documents
    candidate[index].removeFolderMembership(folderID)
    candidate[index].updatedAt = .now
    let stored = persistBatch { [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] }
    guard stored else { return false }
    documents = candidate
    invalidateProjectEvidence([.document(id)])
    announce("フォルダから外しました。成果物は削除していません")
    scheduleUndo(UndoAction(message: "フォルダから外しました") { [weak self] in
      self?.restoreFolderFiling(meetings: [], documents: [previous], sources: []) ?? false
    } finalize: {})
    return true
  }

  /// Moves a mixed selection of records, documents and sources to exactly one
  /// folder (or unfiled) in one stored transaction. Every target is validated
  /// before the write; a failure leaves all collections and references intact.
  @discardableResult
  func moveEntries(_ targets: Set<FolderTarget>, to folderID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    guard !targets.isEmpty else { return true }
    let ids = filingIDs(for: targets)
    guard let plan = FolderFilingPlan(
      meetingIDs: ids.meetings, documentIDs: ids.documents, sourceIDs: ids.sources,
      action: .move(folderID), meetings: meetings, documents: documents,
      projectSources: projectSources, spaces: spaces
    ) else { return false }
    let oldMeetings = meetings.filter { plan.changedMeetingIDs.contains($0.id) }
    let oldDocuments = documents.filter { plan.changedDocumentIDs.contains($0.id) }
    let oldSources = projectSources.filter { plan.changedSourceIDs.contains($0.id) }
    let changed = plan.hasChanges
    guard commitFolderFiling(plan) else { return false }
    if changed {
      scheduleUndo(UndoAction(message: folderID.flatMap { space(id: $0)?.name }.map { "\($0)へ移動しました" } ?? "未分類へ移動しました") { [weak self] in
        self?.restoreFolderFiling(meetings: oldMeetings, documents: oldDocuments, sources: oldSources) ?? false
      } finalize: {})
    }
    return true
  }

  /// Removes one folder reference from a mixed selection in one stored
  /// transaction, keeping every other reference and every file.
  @discardableResult
  func removeEntries(_ targets: Set<FolderTarget>, from folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    guard !targets.isEmpty else { return true }
    let ids = filingIDs(for: targets)
    guard let plan = FolderFilingPlan(
      meetingIDs: ids.meetings, documentIDs: ids.documents, sourceIDs: ids.sources,
      action: .remove(folderID), meetings: meetings, documents: documents,
      projectSources: projectSources, spaces: spaces
    ) else { return false }
    let oldMeetings = meetings.filter { plan.changedMeetingIDs.contains($0.id) }
    let oldDocuments = documents.filter { plan.changedDocumentIDs.contains($0.id) }
    let oldSources = projectSources.filter { plan.changedSourceIDs.contains($0.id) }
    let changed = plan.hasChanges
    guard commitFolderFiling(plan) else { return false }
    if changed {
      scheduleUndo(UndoAction(message: "フォルダから外しました") { [weak self] in
        self?.restoreFolderFiling(meetings: oldMeetings, documents: oldDocuments, sources: oldSources) ?? false
      } finalize: {})
    }
    return true
  }

  /// Restores prior folder placement or link state for the items an action changed.
  @discardableResult
  func restoreFolderFiling(meetings oldMeetings: [Meeting], documents oldDocuments: [MemoraDocument],
                           sources oldSources: [ProjectSource]) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    var nextMeetings = meetings
    var nextDocuments = documents
    var nextSources = projectSources
    for old in oldMeetings {
      guard let index = nextMeetings.firstIndex(where: { $0.id == old.id }) else { continue }
      nextMeetings[index].folderReferences = old.folderReferences
      nextMeetings[index].libraryVisibility = old.libraryVisibility
      nextMeetings[index].updatedAt = .now
    }
    for old in oldDocuments {
      guard let index = nextDocuments.firstIndex(where: { $0.id == old.id }) else { continue }
      nextDocuments[index].folderReferences = old.folderReferences
      nextDocuments[index].libraryVisibility = old.libraryVisibility
      nextDocuments[index].updatedAt = .now
    }
    for old in oldSources {
      guard let index = nextSources.firstIndex(where: { $0.id == old.id }) else { continue }
      nextSources[index].folderReferences = old.folderReferences
      nextSources[index].libraryVisibility = old.libraryVisibility
      nextSources[index].updatedAt = .now
    }
    let changedMeetings = !oldMeetings.isEmpty
    let changedDocuments = !oldDocuments.isEmpty
    let changedSources = !oldSources.isEmpty
    guard changedMeetings || changedDocuments || changedSources else { return true }
    let writes: [(key: String, data: Data)]
    do {
      var batch: [(key: String, data: Data)] = []
      if changedDocuments {
        batch.append((key: StorageKey.documents, data: try RecordStore.encoded(nextDocuments)))
      }
      if changedSources {
        batch.append((key: StorageKey.projectSources, data: try RecordStore.encoded(nextSources)))
      }
      writes = batch
    } catch { return false }
    guard persistBatch(meetings: changedMeetings ? nextMeetings : nil, { writes }) else { return false }
    if changedMeetings {
      meetings = nextMeetings
      for item in oldMeetings { meetingSearchTexts.removeValue(forKey: item.id) }
    }
    if changedDocuments { documents = nextDocuments }
    if changedSources { projectSources = nextSources }
    invalidateProjectEvidence(oldMeetings.map { .meeting($0.id) } + oldDocuments.map { .document($0.id) } + oldSources.map { .source($0.id) })
    return true
  }

  private func filingIDs(for targets: Set<FolderTarget>) -> (meetings: Set<UUID>, documents: Set<UUID>, sources: Set<UUID>) {
    var meetingIDs: Set<UUID> = []
    var documentIDs: Set<UUID> = []
    var sourceIDs: Set<UUID> = []
    for target in targets {
      switch target {
      case .meeting(let id): meetingIDs.insert(id)
      case .document(let id): documentIDs.insert(id)
      case .source(let id): sourceIDs.insert(id)
      }
    }
    return (meetingIDs, documentIDs, sourceIDs)
  }

  private func commitFolderFiling(_ plan: FolderFilingPlan) -> Bool {
    guard plan.hasChanges else { return true }
    let writes: [(key: String, data: Data)]
    do {
      var batch: [(key: String, data: Data)] = []
      if !plan.changedDocumentIDs.isEmpty {
        batch.append((key: StorageKey.documents, data: try RecordStore.encoded(plan.documents)))
      }
      if !plan.changedSourceIDs.isEmpty {
        batch.append((key: StorageKey.projectSources, data: try RecordStore.encoded(plan.projectSources)))
      }
      writes = batch
    } catch {
      return false
    }
    guard persistBatch(meetings: plan.changedMeetingIDs.isEmpty ? nil : plan.meetings, { writes }) else {
      return false
    }
    if !plan.changedMeetingIDs.isEmpty {
      meetings = plan.meetings
      for id in plan.changedMeetingIDs { meetingSearchTexts.removeValue(forKey: id) }
    }
    if !plan.changedDocumentIDs.isEmpty { documents = plan.documents }
    if !plan.changedSourceIDs.isEmpty { projectSources = plan.projectSources }
    invalidateProjectEvidence(
      plan.changedMeetingIDs.map(ProjectCitation.Target.meeting)
        + plan.changedDocumentIDs.map(ProjectCitation.Target.document)
        + plan.changedSourceIDs.map(ProjectCitation.Target.source)
    )
    return true
  }

  /// The one action that removes a file itself, after its impact was shown.
  @discardableResult
  func removeMeetingFromEveryFolder(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
    guard meetings[index].isFiledInAnyFolder else { return true }
    var candidate = meetings
    candidate[index].spaceID = nil
    candidate[index].additionalSpaceIDs = nil
    if candidate[index].isProjectOnlyInLibrary {
      candidate[index].libraryVisibility = .visible
    }
    candidate[index].updatedAt = .now
    let previous = meetings[index]
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    scheduleUndo(UndoAction(message: "フォルダから外しました") { [weak self] in
      self?.restoreFolderFiling(meetings: [previous], documents: [], sources: []) ?? false
    } finalize: {})
    return true
  }
}

extension Meeting {
  /// Removes exactly one folder reference. Unlike deleting a folder, this keeps
  /// the other references and never touches the file.
  mutating func removeFolderMembership(_ id: UUID) {
    removeFolderReference(id)
  }
}

extension MemoraDocument {
  mutating func removeFolderMembership(_ id: UUID) {
    removeFolderReference(id)
  }
}
