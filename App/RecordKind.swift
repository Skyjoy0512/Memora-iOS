import Foundation

/// Every record family that is mirrored by the sync ledger and its own archive.
/// Raw values are part of the sync contract and must stay stable.
enum RecordKind: String, Codable, CaseIterable, Sendable {
  case meeting
  case task
  case folder
  case person
  case journal
  case source
  case document
  case folderChat

  /// The collection key older builds used for the whole array. It is moved to
  /// `legacyKey` rather than deleted when the per-record archive is created.
  var collectionKey: String {
    switch self {
    case .meeting: "memoraMeetings"
    case .task: "memoraTasks"
    case .folder: "memoraSpaces"
    case .person: "memoraPeople"
    case .journal: "memoraLifeLogEntries"
    case .source: "memoraProjectSources.v2"
    case .document: "memoraDocuments"
    case .folderChat: "memoraProjectChats.v2"
    }
  }

  var rowPrefix: String {
    switch self {
    case .meeting: "memora.meeting."
    case .task: "memora.record.task."
    case .folder: "memora.record.folder."
    case .person: "memora.record.person."
    case .journal: "memora.record.journal."
    case .source: "memora.record.source."
    case .document: "memora.record.document."
    case .folderChat: "memora.record.folderChat."
    }
  }

  var manifestKey: String {
    switch self {
    case .meeting: "memora.meetings.archive.v1"
    case .task: "memora.records.tasks.archive.v1"
    case .folder: "memora.records.folders.archive.v1"
    case .person: "memora.records.people.archive.v1"
    case .journal: "memora.records.journal.archive.v1"
    case .source: "memora.records.sources.archive.v1"
    case .document: "memora.records.documents.archive.v1"
    case .folderChat: "memora.records.folderChats.archive.v1"
    }
  }

  var legacyKey: String { collectionKey + ".legacy" }

  var rowKeyRange: (lower: String, upper: String) {
    (rowPrefix, rowPrefix.dropLast() + "/")
  }

  func rowKey(_ id: UUID) -> String {
    rowPrefix + id.uuidString.lowercased()
  }

  /// The timestamp an existing record carries before the ledger existed. A
  /// record without any date gets the epoch rather than the migration time.
  func migrationTimestamp(from payload: Data) -> Date {
    guard let object = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
      return Date(timeIntervalSince1970: 0)
    }
    let candidates: [Any?]
    switch self {
    case .meeting:
      candidates = [object["updatedAt"], object["createdAt"], object["recordedAt"]]
    case .task:
      let trail = object["trail"] as? [String: Any]
      candidates = [trail?["movedAt"], trail?["createdAt"]]
    case .folder:
      candidates = [object["updatedAt"], object["createdAt"], object["pinnedAt"], object["archivedAt"]]
    case .person:
      candidates = []
    case .journal:
      candidates = [object["createdAt"], object["eventDate"]]
    case .source:
      candidates = [object["updatedAt"], object["createdAt"], object["acquiredAt"]]
    case .document:
      candidates = [object["updatedAt"], object["createdAt"]]
    case .folderChat:
      candidates = [object["updatedAt"], object["createdAt"]]
    }
    for case let value as NSNumber in candidates.compactMap({ $0 }) {
      let double = value.doubleValue
      guard double.isFinite else { continue }
      // Codable's default Date encoding is seconds since the 2001 reference date.
      return Date(timeIntervalSinceReferenceDate: double)
    }
    return Date(timeIntervalSince1970: 0)
  }
}
