import Foundation

/// The complete in-memory result of moving or unlinking a mixed selection of
/// records, documents and sources. Nothing is written here: callers persist
/// the changed collections in one batch and only publish after it succeeds.
struct FolderFilingPlan: Equatable {
  enum Action: Equatable {
    case move(UUID?)
    case remove(UUID)
  }

  let meetings: [Meeting]
  let documents: [MemoraDocument]
  let projectSources: [ProjectSource]
  let changedMeetingIDs: Set<UUID>
  let changedDocumentIDs: Set<UUID>
  let changedSourceIDs: Set<UUID>

  var hasChanges: Bool {
    !changedMeetingIDs.isEmpty || !changedDocumentIDs.isEmpty || !changedSourceIDs.isEmpty
  }

  init?(
    meetingIDs: Set<UUID>,
    documentIDs: Set<UUID>,
    sourceIDs: Set<UUID>,
    action: Action,
    meetings: [Meeting],
    documents: [MemoraDocument],
    projectSources: [ProjectSource],
    spaces: [MemoraSpace],
    now: Date = .now
  ) {
    guard !meetingIDs.isEmpty || !documentIDs.isEmpty || !sourceIDs.isEmpty else { return nil }
    guard meetingIDs.isSubset(of: Set(meetings.map(\.id))),
          documentIDs.isSubset(of: Set(documents.map(\.id))),
          sourceIDs.isSubset(of: Set(projectSources.map(\.id))) else { return nil }
    switch action {
    case .move(let destination):
      guard destination == nil || spaces.contains(where: { $0.id == destination }) else { return nil }
    case .remove(let folderID):
      guard spaces.contains(where: { $0.id == folderID }) else { return nil }
    }

    var nextMeetings = meetings
    var nextDocuments = documents
    var nextSources = projectSources
    var changedMeetings: Set<UUID> = []
    var changedDocuments: Set<UUID> = []
    var changedSources: Set<UUID> = []

    for index in nextMeetings.indices where meetingIDs.contains(nextMeetings[index].id) {
      var value = nextMeetings[index]
      switch action {
      case .move(let destination):
        value.folderReferences = FolderReferences(canonical: destination)
      case .remove(let folderID):
        value.removeFolderReference(folderID)
      }
      guard value != nextMeetings[index] else { continue }
      value.updatedAt = now
      nextMeetings[index] = value
      changedMeetings.insert(value.id)
    }

    for index in nextDocuments.indices where documentIDs.contains(nextDocuments[index].id) {
      var value = nextDocuments[index]
      switch action {
      case .move(let destination):
        value.folderReferences = FolderReferences(canonical: destination)
      case .remove(let folderID):
        value.removeFolderReference(folderID)
      }
      guard value != nextDocuments[index] else { continue }
      value.updatedAt = now
      nextDocuments[index] = value
      changedDocuments.insert(value.id)
    }

    for index in nextSources.indices where sourceIDs.contains(nextSources[index].id) {
      var value = nextSources[index]
      switch action {
      case .move(let destination):
        value.folderReferences = FolderReferences(canonical: destination)
      case .remove(let folderID):
        value.removeFolderReference(folderID)
      }
      guard value != nextSources[index] else { continue }
      value.updatedAt = now
      nextSources[index] = value
      changedSources.insert(value.id)
    }

    self.meetings = nextMeetings
    self.documents = nextDocuments
    self.projectSources = nextSources
    self.changedMeetingIDs = changedMeetings
    self.changedDocumentIDs = changedDocuments
    self.changedSourceIDs = changedSources
  }
}
