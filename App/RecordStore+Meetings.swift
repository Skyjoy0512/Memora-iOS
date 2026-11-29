import Foundation

/// Stores the record collection as one document per record.
///
/// The records are written here rather than in `RecordStore` so the document
/// store itself stays independent of `Meeting`; a check that only needs the
/// document store does not have to compile the record model. The transaction is
/// still `RecordStore`'s: rows, the manifest and the operation's other
/// documents commit together or not at all.
extension RecordStore {
  /// The records the last successful commit wrote, so a save only encodes the
  /// rows that changed. Seeded from the archive when the app loads. Touched
  /// only on the persistence queue, which is what keeps a diff honest.
  nonisolated(unsafe) private static var meetingBase: [Meeting]?
  /// Set when a load found an archive that could not be served. Every write
  /// through this store is refused until a later load succeeds, so a detected
  /// archive is never rebuilt over. Guarded by the persistence queue.
  nonisolated(unsafe) private static var meetingLoadFailed = false

  /// Saves the records off the caller's turn. Only the documents that changed
  /// are encoded and written.
  static func saveMeetings(
    _ meetings: [Meeting],
    onFailure: (@MainActor () -> Void)? = nil,
    onComplete: (@MainActor () -> Void)? = nil
  ) {
    let key = MemoraModel.StorageKey.meetings
    let generation = beginBackgroundSave(key)
    queue.async {
      // A newer save supersedes this snapshot; encoding it would repeat work.
      guard isCurrentBackgroundSave(key, generation) else { return }
      do {
        try commitMeetingsLocked(writes: [], removing: [], expecting: [], meetings: meetings)
        if let onComplete { Task { @MainActor in onComplete() } }
      } catch {
        Task { @MainActor in onFailure?() }
      }
    }
  }

  /// The records, saved on the caller's turn and reported before continuing.
  /// It joins the persistence queue so it sees the same base and failure latch
  /// as a queued save.
  static func saveMeetingsNow(_ meetings: [Meeting]) throws {
    try queue.sync {
      try commitMeetingsLocked(writes: [], removing: [], expecting: [], meetings: meetings)
    }
  }

  /// The same commit, with the record rows that belong to the operation. The
  /// rows, the manifest and the other documents land in one transaction.
  static func commitNow(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    meetings: [Meeting],
    prepared: [UUID: Data] = [:]
  ) throws {
    // The companion drafts are settled only for the keys this operation owns.
    // Capture them before waiting, since a queued save may finish while the
    // transaction is in the writer queue.
    let revisions = dataWriteRevisions(for: writes.map(\.key) + removals)
    try queue.sync {
      try commitMeetingsLocked(writes: writes, removing: removals, expecting: [],
                               meetings: meetings, prepared: prepared)
    }
    settleDataWrites(revisions)
  }

  /// The awaitable form, for a screen that must not wait on disk.
  static func commitAsync(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    meetings: [Meeting]?
  ) async throws {
    let revisions = dataWriteRevisions(for: writes.map(\.key) + removals)
    try await withCheckedThrowingContinuation { continuation in
      queue.async {
        do {
          try commitMeetingsLocked(writes: writes, removing: removals, expecting: [], meetings: meetings)
          continuation.resume()
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
    settleDataWrites(revisions)
  }

  /// Runs inside the writer queue, so the diff base cannot be replaced between
  /// choosing what to write and writing it.
  nonisolated static func commitMeetingsLocked(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    expecting expected: [(key: String, data: Data?)],
    meetings: [Meeting]?,
    prepared: [UUID: Data] = [:]
  ) throws {
    // A load that failed closes the writer, not only the screen: a queued save
    // must not rebuild an archive whose damage was just detected.
    guard !meetingLoadFailed else { throw MeetingArchive.Failure.unreadable }
    var documents = writes
    var removals = removals
    var expected = expected
    if let meetings {
      let change: MeetingArchive.Change
      if meetingBase == nil {
        // A nil base may only create the archive when it is truly absent. A
        // missing manifest beside rows or a retired copy is damage, so there is
        // nothing safe to rebuild from and no fallback to the retired payload.
        guard MeetingArchive.isAbsent(LocalStore.shared) else {
          throw MeetingArchive.Failure.conflict
        }
        let source: Data?
        switch LocalStore.shared.readOutcome(MeetingRowStaging.collectionKey) {
        case .data(let data): source = data
        case .missing: source = nil
        case .failed: throw LocalStore.StoreError.open(0)
        }
        change = try MeetingArchive.change(from: nil, to: meetings, collection: source,
                                            prepared: prepared)
        documents.append((key: MeetingArchive.manifestKey,
                          data: try MeetingArchive.manifestData(change.manifest)))
        // The switch lands only over the exact collection the model loaded and
        // only while neither the manifest nor a retired copy has appeared.
        expected.append((MeetingRowStaging.collectionKey, source))
        expected.append((MeetingArchive.manifestKey, nil))
        expected.append((MeetingArchive.legacyKey, nil))
        if let source {
          documents.append((key: MeetingArchive.legacyKey, data: source))
        }
      } else {
        change = try MeetingArchive.change(from: meetingBase, to: meetings, collection: nil,
                                            prepared: prepared)
        if change.manifestChanged {
          documents.append((key: MeetingArchive.manifestKey,
                            data: try MeetingArchive.manifestData(change.manifest)))
        }
      }
      documents += change.documents
      // A new archive was proven absent above, so there are no stale rows to
      // scan for. Ordinary edits write only the changed rows.
      removals += change.removals
    }
    let landed = try commitDocumentsLocked(writes: documents, removing: removals, expecting: expected)
    guard landed else { throw MeetingArchive.Failure.conflict }
    if let meetings { meetingBase = meetings }
  }

  /// What the archive holds, or nil when the collection document is still the
  /// authority. The read, the diff base and the failure latch move together on
  /// the persistence queue, so a save cannot start from a different answer.
  static func loadMeetings() -> MeetingArchive.Load {
    queue.sync {
      let outcome = MeetingArchive.load(LocalStore.shared)
      switch outcome {
      case .records(let records):
        meetingBase = records
        meetingLoadFailed = false
      case .absent:
        meetingBase = nil
        meetingLoadFailed = false
      case .invalid:
        meetingBase = nil
        meetingLoadFailed = true
      }
      return outcome
    }
  }

  /// The whole collection as stored, for checks that compare what was written
  /// with what the app shows. Prefers the rows; uses the original collection
  /// only while the archive is truly absent. A damaged archive has no fallback.
  static func storedMeetings() -> [Meeting]? {
    switch loadMeetings() {
    case .records(let records): return records
    case .absent:
      guard case .data(let data) = load(MemoraModel.StorageKey.meetings) else { return nil }
      return try? JSONDecoder().decode([Meeting].self, from: data)
    case .invalid:
      return nil
    }
  }

  /// Records read by another route become the diff base, so the first save
  /// after a restore does not rewrite every row.
  static func seedMeetingBase(_ meetings: [Meeting]) {
    queue.sync {
      meetingBase = meetings
      meetingLoadFailed = false
    }
  }
}
