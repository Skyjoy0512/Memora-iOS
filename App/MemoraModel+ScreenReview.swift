#if DEBUG
import Foundation

extension MemoraModel {
  /// Debug-only review fixture. Release builds never compile test sample injection.
  @discardableResult
  func addScreenReviewSamples() -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    let sampleMeetings = ScreenReviewSamples.meetings()
    let unavailableIDs = Set(meetings.map(\.id) + trashedRecords.map(\.id))
    let addedMeetings = sampleMeetings.filter { !unavailableIDs.contains($0.id) }
    let nextMeetings = addedMeetings + meetings
    let nextSpaces = addingMissing([MemoraSpace(id: ScreenReviewSamples.spaceID,
      name: "画面確認（サンプル）", symbol: "folder", tone: MemoraTone.ha.rawValue)], to: spaces)
    let nextPeople = addingMissing(ScreenReviewSamples.people(), to: people)
    let presentIDs = Set(nextMeetings.map(\.id))
    let nextTasks = addingMissing(ScreenReviewSamples.tasks().filter {
      $0.meetingID.map(presentIDs.contains) ?? false
    }, to: tasks)
    let nextJournal = addingMissing(ScreenReviewSamples.journal(for: sampleMeetings).filter {
      $0.meetingID.map(presentIDs.contains) ?? false
    }, to: lifeLogEntries)
    let nextDocuments = addingMissing(ScreenReviewSamples.documents(), to: documents)
    let nextHistory = addingMissing([ScreenReviewSamples.history()], to: aiHistory)
    guard persistBatch(meetings: nextMeetings, { [
      (key: StorageKey.spaces, data: try RecordStore.encoded(nextSpaces)),
      (key: StorageKey.people, data: try RecordStore.encoded(nextPeople)),
      (key: StorageKey.tasks, data: try RecordStore.encoded(nextTasks)),
      (key: StorageKey.lifeLogEntries, data: try encodedPersistableLifeLogEntries(nextJournal)),
      (key: StorageKey.documents, data: try RecordStore.encoded(nextDocuments)),
      (key: StorageKey.aiHistory, data: try RecordStore.encoded(nextHistory))
    ] }) else { return false }
    meetings = nextMeetings
    spaces = nextSpaces
    people = nextPeople
    tasks = nextTasks
    lifeLogEntries = nextJournal
    documents = nextDocuments
    aiHistory = nextHistory
    selectedTab = .library
    libraryPath = []
    return true
  }

  @discardableResult
  func addFolderReviewSamples() -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    let nextSpaces = addingMissing(FolderReviewSamples.spaces, to: spaces)
    let nextMeetings = addingMissing(FolderReviewSamples.meetings, to: meetings)
    let nextDocuments = addingMissing(FolderReviewSamples.documents, to: documents)
    let nextSources = addingMissing(FolderReviewSamples.sources, to: projectSources)
    guard persistBatch(meetings: nextMeetings, { [
      (key: StorageKey.spaces, data: try RecordStore.encoded(nextSpaces)),
      (key: StorageKey.documents, data: try RecordStore.encoded(nextDocuments)),
      (key: StorageKey.projectSources, data: try RecordStore.encoded(nextSources))
    ] }) else { return false }
    meetings = nextMeetings
    spaces = nextSpaces
    documents = nextDocuments
    projectSources = nextSources
    selectedTab = .library
    libraryPath = []
    return true
  }


  /// Adds the file-type review set: Table/PDF/Text/Audio sources and artifacts
  /// with fixed dates and no real files.
  @discardableResult
  func addFileIconReviewSamples() -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    let nextSpaces = addingMissing([FileIconReviewSamples.folder], to: spaces)
    let nextSources = addingMissing(FileIconReviewSamples.sources, to: projectSources)
    let nextDocuments = addingMissing(FileIconReviewSamples.documents, to: documents)
    guard persistBatch(meetings: meetings, { [
      (key: StorageKey.spaces, data: try RecordStore.encoded(nextSpaces)),
      (key: StorageKey.projectSources, data: try RecordStore.encoded(nextSources)),
      (key: StorageKey.documents, data: try RecordStore.encoded(nextDocuments))
    ] }) else { return false }
    spaces = nextSpaces
    projectSources = nextSources
    documents = nextDocuments
    selectedTab = .library
    libraryPath = []
    return true
  }

  @discardableResult
  func removeFolderReviewSamples() -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    let keptMeetings = meetings.filter { !FolderReviewSamples.meetingIDs.contains($0.id) }
    let keptDocuments = documents.filter { !FolderReviewSamples.documentIDs.contains($0.id) }
    let keptSources = projectSources.filter { !FolderReviewSamples.sourceIDs.contains($0.id) }
    let referenced = Set(keptMeetings.compactMap(\.spaceID) + keptDocuments.compactMap(\.spaceID)
      + keptSources.compactMap(\.projectID))
    let keptSpaces = spaces.filter { !FolderReviewSamples.spaceIDs.contains($0.id) || referenced.contains($0.id) }
    guard persistBatch(meetings: keptMeetings, { [
      (key: StorageKey.spaces, data: try RecordStore.encoded(keptSpaces)),
      (key: StorageKey.documents, data: try RecordStore.encoded(keptDocuments)),
      (key: StorageKey.projectSources, data: try RecordStore.encoded(keptSources))
    ] }) else { return false }
    meetings = keptMeetings
    documents = keptDocuments
    projectSources = keptSources
    spaces = keptSpaces
    libraryPath.removeAll { route in
      if case .space(let id) = route { return !keptSpaces.contains(where: { $0.id == id }) }
      return false
    }
    return true
  }

  private func addingMissing<Item: Identifiable>(_ samples: [Item], to existing: [Item]) -> [Item] {
    let ids = Set(existing.map(\.id))
    return samples.filter { !ids.contains($0.id) } + existing
  }
}
#endif
