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
    var candidate = meetings
    if candidate[index].spaceID == nil {
      candidate[index].spaceID = folderID
    } else {
      var references = candidate[index].additionalSpaceIDs ?? []
      guard references.count < 32 else { return false }
      references.append(folderID)
      candidate[index].additionalSpaceIDs = references
    }
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    invalidateProjectEvidence([.meeting(id)])
    prepareAutoFilingOffer(meetingID: id, folderID: folderID)
    announce("\(space(id: folderID)?.name ?? "フォルダ")に追加しました")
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
    var candidate = meetings
    candidate[index].removeFolderMembership(folderID)
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    invalidateProjectEvidence([.meeting(id)])
    announce("フォルダから外しました。ファイルは削除していません")
    return true
  }

  @discardableResult
  func linkDocument(_ id: UUID, toFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: folderID) != nil,
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    if documents[index].referencesFolder(folderID) { return true }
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
    return true
  }

  @discardableResult
  func unlinkDocument(_ id: UUID, fromFolder folderID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    guard documents[index].referencesFolder(folderID) else { return true }
    var candidate = documents
    candidate[index].removeFolderMembership(folderID)
    candidate[index].updatedAt = .now
    let stored = persistBatch { [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] }
    guard stored else { return false }
    documents = candidate
    invalidateProjectEvidence([.document(id)])
    announce("フォルダから外しました。成果物は削除していません")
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
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetings = candidate
    return true
  }
}

extension Meeting {
  /// Removes exactly one folder reference. Unlike deleting a folder, this keeps
  /// the other references and never touches the file.
  mutating func removeFolderMembership(_ id: UUID) {
    var references = additionalSpaceIDs ?? []
    references.removeAll { $0 == id }
    if spaceID == id {
      if let promoted = references.first {
        spaceID = promoted
        references.removeAll { $0 == promoted }
      } else {
        spaceID = nil
      }
    }
    additionalSpaceIDs = references.isEmpty ? nil : references
    if !isFiledInAnyFolder, isProjectOnlyInLibrary {
      libraryVisibility = .visible
    }
  }
}

extension MemoraDocument {
  mutating func removeFolderMembership(_ id: UUID) {
    var references = additionalSpaceIDs ?? []
    references.removeAll { $0 == id }
    if spaceID == id {
      if let promoted = references.first {
        spaceID = promoted
        references.removeAll { $0 == promoted }
      } else {
        spaceID = nil
      }
    }
    additionalSpaceIDs = references.isEmpty ? nil : references
    if !isFiledInAnyFolder, isProjectOnlyInLibrary {
      libraryVisibility = .visible
    }
  }
}
