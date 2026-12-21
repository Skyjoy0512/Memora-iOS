import Foundation

extension MemoraModel {
  /// One request per view evaluation. A blank query never reads the source
  /// collection, and the full fingerprint is reused until a source changes.
  func sourceSearchRequest(for query: String) -> SourceSearchRequest {
    let generation = aiWorkspaceGeneration
    let team = currentTeamID
    let protected = isStoreProtected
    let restoring = isRestoring
    guard CollectionSearch.hasQuery(query) else {
      return SourceSearchRequest.empty(query: query, workspaceGeneration: generation,
        currentTeamID: team, isStoreProtected: protected, isRestoring: restoring)
    }
    let sources = projectSources
    let fingerprint: Int
    if let cached = cachedSourceSearchFingerprint {
      fingerprint = cached
    } else {
      let value = SourceSearchRequest.fingerprint(of: sources)
      cachedSourceSearchFingerprint = value
      fingerprint = value
    }
    return SourceSearchRequest(query: query, sourceFingerprint: fingerprint,
      sourceCount: sources.count, workspaceGeneration: generation,
      currentTeamID: team, isStoreProtected: protected, isRestoring: restoring)
  }

  func homeSearchRequest(for query: String) -> HomeSearchRequest {
    HomeSearchRequest(query: query, revision: collectionSearchRevision,
      workspaceGeneration: aiWorkspaceGeneration, currentTeamID: currentTeamID,
      isRestoring: isRestoring, isStoreProtected: isStoreProtected)
  }

  /// Built once per record/folder change; a cache hit still accesses the
  /// observable inputs so SwiftUI keeps observing changes.
  func homeSearchCandidates() -> [HomeSearchCandidate] {
    access(keyPath: \.meetings)
    access(keyPath: \.spaces)
    if let cached = homeSearchSnapshot { return cached }
    let spacesByID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let candidates = meetingsNewestFirst.map { meeting in
      let folderNames = meeting.folderIDs.compactMap { spacesByID[$0]?.name }
      return HomeSearchCandidate(id: meeting.id, text: searchText(for: meeting),
                                 folderNames: folderNames)
    }
    homeSearchSnapshot = candidates
    return candidates
  }

  /// Matches Home rows off the main actor. Cancellation is checked often so
  /// typing another character cannot leave a stale long scan running.
  func homeMeetingMatches(query: String) async -> [UUID] {
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !needle.isEmpty else { return [] }
    let candidates = homeSearchCandidates()
    let startedAt = Date()
    let job = Task.detached(priority: .userInitiated) { () -> (ids: [UUID], cancelled: Bool) in
      var ids: [UUID] = []
      for (index, candidate) in candidates.enumerated() {
        if index & 31 == 0, Task.isCancelled { return ([], true) }
        if candidate.text.localizedStandardContains(needle)
          || candidate.folderNames.contains(where: { $0.localizedStandardContains(needle) }) {
          ids.append(candidate.id)
        }
      }
      return (ids, Task.isCancelled)
    }
    let result = await withTaskCancellationHandler {
      await job.value
    } onCancel: {
      job.cancel()
    }
    #if canImport(UIKit)
    if !result.cancelled {
      PerformanceLog.recordFromAnyThread(
        "検索（ホーム照合）",
        milliseconds: Date().timeIntervalSince(startedAt) * 1_000,
        count: result.ids.count
      )
    }
    #endif
    return result.cancelled ? [] : result.ids
  }

  /// The Library's local rows as precomputed candidates. Folder search passes
  /// its subtree set so candidates outside the folder are skipped before any
  /// long text is compared.
  func librarySearchCandidates() -> [LibrarySearchCandidate] {
    access(keyPath: \.meetings)
    access(keyPath: \.projectSources)
    access(keyPath: \.documents)
    if let cached = librarySearchSnapshot { return cached }
    var candidates: [LibrarySearchCandidate] = []
    candidates.reserveCapacity(meetings.count + projectSources.count + documents.count)
    for meeting in meetings {
      let ref = LibraryEntryRef(kind: .meeting, id: meeting.id, date: meeting.createdAt)
      candidates.append(LibrarySearchCandidate(ref: ref, text: searchText(for: meeting),
                                               folderIDs: meeting.folderIDs))
    }
    for source in projectSources {
      let ref = LibraryEntryRef(kind: .source, id: source.id, date: source.createdAt)
      candidates.append(LibrarySearchCandidate(
        ref: ref, text: [source.title, source.summary ?? ""].joined(separator: "\n"),
        folderIDs: source.folderIDs))
    }
    for document in documents {
      let ref = LibraryEntryRef(kind: .document, id: document.id, date: document.updatedAt)
      candidates.append(LibrarySearchCandidate(
        ref: ref, text: [document.displayTitle, document.preview].joined(separator: "\n"),
        folderIDs: document.folderIDs))
    }
    librarySearchSnapshot = candidates
    return candidates
  }

  func localLibraryMatches(query: String, folderScope: Set<UUID>?,
                           includesDocuments: Bool) async -> [LibraryEntryRef] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    let candidates = librarySearchCandidates()
    let startedAt = Date()
    let job = Task.detached(priority: .userInitiated) { () -> (refs: [LibraryEntryRef], cancelled: Bool) in
      var matches: [LibraryEntryRef] = []
      matches.reserveCapacity(min(256, candidates.count))
      for (index, candidate) in candidates.enumerated() {
        if index & 63 == 0, Task.isCancelled { return ([], true) }
        if !includesDocuments, candidate.ref.kind == .document { continue }
        if let folderScope, !candidate.folderIDs.contains(where: folderScope.contains) { continue }
        if CollectionSearch.matches(trimmed, fields: [candidate.text]) {
          matches.append(candidate.ref)
        }
      }
      return (matches, Task.isCancelled)
    }
    let result = await withTaskCancellationHandler {
      await job.value
    } onCancel: {
      job.cancel()
    }
    #if canImport(UIKit)
    if !result.cancelled {
      PerformanceLog.recordFromAnyThread(
        "検索（ローカル照合）",
        milliseconds: Date().timeIntervalSince(startedAt) * 1_000,
        count: result.refs.count
      )
    }
    #endif
    return result.cancelled ? [] : result.refs
  }

  /// Maps an already ordered reference list back to the current stored rows.
  func libraryEntry(for ref: LibraryEntryRef) -> LibraryEntry? {
    switch ref.kind {
    case .meeting:
      guard let meeting = meeting(id: ref.id) else { return nil }
      return .meeting(meeting)
    case .source:
      guard let source = source(id: ref.id) else { return nil }
      return .source(source)
    case .document:
      guard let document = documents.first(where: { $0.id == ref.id }) else { return nil }
      return .document(document)
    }
  }

  func libraryEntryRef(kind: LibraryEntryRef.Kind, id: UUID) -> LibraryEntryRef? {
    switch kind {
    case .meeting:
      guard let meeting = meeting(id: id) else { return nil }
      return LibraryEntryRef(kind: .meeting, id: meeting.id, date: meeting.createdAt)
    case .source:
      guard let source = source(id: id) else { return nil }
      return LibraryEntryRef(kind: .source, id: source.id, date: source.createdAt)
    case .document:
      guard let document = documents.first(where: { $0.id == id }) else { return nil }
      return LibraryEntryRef(kind: .document, id: document.id, date: document.updatedAt)
    }
  }
}
