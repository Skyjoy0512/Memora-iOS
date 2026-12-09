import Foundation

/// One stored item a folder action can address, regardless of which model holds
/// it. The identifier is the item's own UUID; the case says where to read it.
enum FolderTarget: Hashable, Identifiable {
  case meeting(UUID)
  case document(UUID)
  case source(UUID)

  var id: String {
    switch self {
    case .meeting(let id): "meeting-\(id)"
    case .document(let id): "document-\(id)"
    case .source(let id): "source-\(id)"
    }
  }

  var itemID: UUID {
    switch self {
    case .meeting(let id), .document(let id), .source(let id): id
    }
  }

  var title: String {
    switch self {
    case .meeting: "議事録"
    case .document: "成果物"
    case .source: "資料"
    }
  }
}

@MainActor
extension FolderTarget {
  func folderIDs(in model: MemoraModel) -> [UUID] {
    switch self {
    case .meeting(let id): model.meeting(id: id)?.folderIDs ?? []
    case .document(let id): model.document(id: id)?.folderIDs ?? []
    case .source(let id): model.source(id: id)?.folderIDs ?? []
    }
  }

  func primaryFolderID(in model: MemoraModel) -> UUID? {
    switch self {
    case .meeting(let id): model.meeting(id: id)?.spaceID
    case .document(let id): model.document(id: id)?.spaceID
    case .source(let id): model.source(id: id)?.projectID
    }
  }

  func isInFolder(_ folderID: UUID, in model: MemoraModel) -> Bool {
    folderIDs(in: model).contains(folderID)
  }

  @discardableResult
  func add(to folderID: UUID, in model: MemoraModel) -> Bool {
    switch self {
    case .meeting(let id): return model.linkMeeting(id, toFolder: folderID)
    case .document(let id): return model.linkDocument(id, toFolder: folderID)
    case .source(let id): return model.linkProjectSource(id, to: folderID)
    }
  }

  @discardableResult
  func remove(from folderID: UUID, in model: MemoraModel) -> Bool {
    switch self {
    case .meeting(let id): return model.unlinkMeeting(id, fromFolder: folderID)
    case .document(let id): return model.unlinkDocument(id, fromFolder: folderID)
    case .source(let id): return model.unlinkProjectSource(id, from: folderID)
    }
  }

  @discardableResult
  func move(to folderID: UUID?, in model: MemoraModel) -> Bool {
    switch self {
    case .meeting(let id): return model.moveMeetings([id], to: folderID)
    case .document(let id): return model.moveDocument(id, to: folderID)
    case .source(let id):
      guard let folderID else { return false }
      return model.linkProjectSource(id, to: folderID)
    }
  }
}
