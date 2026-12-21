import Foundation

/// Identifies a source search without holding the sources themselves. The
/// fingerprint covers only what a global or project-scoped search can read, so
/// editing metadata or timestamps does not start another search.
struct SourceSearchRequest: Hashable {
  var query: String
  var sourceFingerprint: Int
  var sourceCount: Int
  var workspaceGeneration: UUID
  var currentTeamID: String? = nil
  var isStoreProtected = false
  var isRestoring = false

  var hasSources: Bool { sourceCount > 0 }

  var hasQuery: Bool { CollectionSearch.hasQuery(query) }

  static func empty(query: String, workspaceGeneration: UUID,
                    currentTeamID: String? = nil, isStoreProtected: Bool = false,
                    isRestoring: Bool = false) -> SourceSearchRequest {
    SourceSearchRequest(query: query, sourceFingerprint: 0, sourceCount: 0,
      workspaceGeneration: workspaceGeneration, currentTeamID: currentTeamID,
      isStoreProtected: isStoreProtected, isRestoring: isRestoring)
  }

  static func make(query: String, sources: [ProjectSource], workspaceGeneration: UUID,
                   currentTeamID: String? = nil, isStoreProtected: Bool = false,
                   isRestoring: Bool = false) -> SourceSearchRequest {
    guard CollectionSearch.hasQuery(query) else {
      return .empty(query: query, workspaceGeneration: workspaceGeneration,
                    currentTeamID: currentTeamID, isStoreProtected: isStoreProtected,
                    isRestoring: isRestoring)
    }
    return SourceSearchRequest(query: query, sourceFingerprint: fingerprint(of: sources),
      sourceCount: sources.count, workspaceGeneration: workspaceGeneration,
      currentTeamID: currentTeamID, isStoreProtected: isStoreProtected,
      isRestoring: isRestoring)
  }

  /// Hashes only the fields a title or source-text search reads. The result
  /// is cached by the model until the source collection changes, so typing
  /// another character never rescans the whole source list.
  static func fingerprint(of sources: [ProjectSource]) -> Int {
    let startedAt = Date()
    defer {
      #if canImport(UIKit)
      PerformanceLog.recordFromAnyThread(
        "検索（資料指紋）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: sources.count
      )
      #endif
    }
    var hasher = Hasher()
    for source in sources {
      hasher.combine(source.id)
      hasher.combine(source.projectID)
      hasher.combine(source.additionalProjectIDs)
      hasher.combine(source.kind)
      hasher.combine(source.title)
      hasher.combine(source.summary)
      hasher.combine(source.originalURL)
      hasher.combine(source.localFileReference)
      hasher.combine(source.extractedTextReference)
      hasher.combine(source.contentFingerprint)
      hasher.combine(source.processingStatus)
      hasher.combine(source.textCoverage)
      // Privacy equality includes its revision timestamp, the same value the
      // stale-evidence guard reads; hashing only the flags could leave a
      // rejected match uncorrected under an unchanged request identity.
      hasher.combine(source.privacy)
      hasher.combine(source.errorInformation)
    }
    return hasher.finalize()
  }
}
