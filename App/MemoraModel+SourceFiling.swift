import Foundation

extension MemoraModel {
  /// Folders an imported source may belong to, based only on words the folder
  /// already holds. A source that already belongs somewhere is never suggested
  /// that same folder; nothing is moved without a tap.
  func sourceFilingSuggestions(for sourceID: UUID) -> [SourceFilingSuggestion] {
    guard !isRestoring, !isStoreProtected, currentTeamID == nil,
          let source = source(id: sourceID) else { return [] }
    let excluded = Set(source.folderIDs)
    let metadata = (source.metadata ?? [:]).sorted { $0.key < $1.key }
      .map(\.value).joined(separator: " ")
    let sourceText = [
      source.title,
      source.summary ?? "",
      source.originalURL?.absoluteString ?? "",
      metadata
    ].joined(separator: "\n")
    guard sourceText.count >= 20 else { return [] }

    // One pass over the records, keeping a bounded sample per folder.
    var recordsByFolder: [UUID: [Meeting]] = [:]
    var countByFolder: [UUID: Int] = [:]
    for meeting in meetings {
      for folderID in meeting.folderIDs {
        let count = countByFolder[folderID, default: 0]
        guard count < 40 else { continue }
        countByFolder[folderID] = count + 1
        recordsByFolder[folderID, default: []].append(meeting)
      }
    }

    let folders = spaces.filter { $0.archivedAt == nil && !excluded.contains($0.id) }
      .map { space -> SourceFilingSuggestionBuilder.Folder in
        let recordTexts = (recordsByFolder[space.id] ?? []).map { meeting in
          meeting.displayTitle + "\n" + String(meeting.summaryPreview.prefix(600))
        }
        let knowledgeTexts = knowledgeItems(inFolderIDs: [space.id]).prefix(40).map { item in
          item.subject + "\n" + item.currentValue
        }
        return SourceFilingSuggestionBuilder.Folder(
          id: space.id, name: space.name,
          recordTexts: recordTexts, knowledgeTexts: Array(knowledgeTexts))
      }
    return SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: source.title, sourceText: sourceText, folders: folders, limit: 2)
  }
}
