import Foundation

/// Builds the scopes the app actually offers. Every builder takes the original
/// collection as it is stored; none of them consults derived rows.
enum KnowledgeScopeBuilder {
  static func global(meetings: [Meeting], sources: [ProjectSource],
                     workspaceID: String?) -> KnowledgeScope {
    var ids = Set(meetings.map(\.id))
    ids.formUnion(sources.map(\.id))
    return KnowledgeScope(kind: .global, identifier: "global", sourceIDs: ids,
                          workspaceID: workspaceID)
  }

  static func folder(_ folderIDs: Set<UUID>, meetings: [Meeting], sources: [ProjectSource],
                     workspaceID: String?) -> KnowledgeScope {
    var ids = Set(meetings.filter { !Set($0.folderIDs).isDisjoint(with: folderIDs) }.map(\.id))
    ids.formUnion(sources.filter { !Set($0.folderIDs).isDisjoint(with: folderIDs) }.map(\.id))
    let key = folderIDs.map(\.uuidString).sorted().joined(separator: ",")
    return KnowledgeScope(kind: .folder, identifier: "folder:" + key, sourceIDs: ids,
                          workspaceID: workspaceID)
  }

  static func series(_ seriesID: String, meetings: [Meeting],
                     workspaceID: String?) -> KnowledgeScope {
    let ids = Set(meetings.filter { $0.calendarSeriesID == seriesID }.map(\.id))
    return KnowledgeScope(kind: .series, identifier: "series:" + seriesID, sourceIDs: ids,
                          workspaceID: workspaceID)
  }

  static func source(_ id: UUID, workspaceID: String?) -> KnowledgeScope {
    KnowledgeScope(kind: .source, identifier: "source:" + id.uuidString,
                   sourceIDs: [id], workspaceID: workspaceID)
  }

  static func person(_ id: UUID, meetings: [Meeting], workspaceID: String?) -> KnowledgeScope {
    let ids = Set(meetings.filter { $0.participantIDs?.contains(id) == true }.map(\.id))
    return KnowledgeScope(kind: .person, identifier: "person:" + id.uuidString,
                          sourceIDs: ids, workspaceID: workspaceID)
  }

  /// The originals extraction compares a new record with: the same folder or
  /// the same calendar series, resolved directly from the originals. A record
  /// with neither compares only with itself, which keeps two unrelated projects
  /// apart.
  static func extraction(meeting: Meeting, meetings: [Meeting],
                         workspaceID: String?) -> KnowledgeScope {
    let folderIDs = Set(meeting.folderIDs)
    let series = meeting.calendarSeriesID
    guard !folderIDs.isEmpty || series != nil else {
      return KnowledgeScope(kind: .source, identifier: "source:" + meeting.id.uuidString,
                            sourceIDs: [meeting.id], workspaceID: workspaceID)
    }
    var ids: Set<UUID> = [meeting.id]
    for other in meetings where other.id != meeting.id {
      let sameFolder = !folderIDs.isEmpty && !Set(other.folderIDs).isDisjoint(with: folderIDs)
      let sameSeries = series != nil && other.calendarSeriesID == series
      if sameFolder || sameSeries { ids.insert(other.id) }
    }
    let key = !folderIDs.isEmpty
      ? "folder:" + folderIDs.map(\.uuidString).sorted().joined(separator: ",")
      : "series:" + (series ?? "")
    return KnowledgeScope(kind: folderIDs.isEmpty ? .series : .folder,
                          identifier: key, sourceIDs: ids, workspaceID: workspaceID)
  }
}
