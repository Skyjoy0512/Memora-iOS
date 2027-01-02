import Foundation
import Synchronization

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
    prepared: [UUID: Data] = [:],
    timingLabel: String? = nil,
    timestampPolicy: RecordLedgerTimestampPolicy = .changeTime
  ) throws {
    // The companion drafts are settled only for the keys this operation owns.
    // Capture them before waiting, since a queued save may finish while the
    // transaction is in the writer queue.
    let revisions = dataWriteRevisions(for: writes.map(\.key) + removals)
    let waitStartedAt = Date()
    try queue.sync {
      #if canImport(UIKit)
      if let timingLabel {
        RecordStore.recordTiming(timingLabel, phase: "直列待機", startedAt: waitStartedAt)
      }
      #endif
      try commitMeetingsLocked(writes: writes, removing: removals, expecting: [],
                               meetings: meetings, prepared: prepared, timingLabel: timingLabel,
                               timestampPolicy: timestampPolicy)
    }
    settleDataWrites(revisions)
  }

  /// The awaitable form, for a screen that must not wait on disk.
  ///
  /// The snapshot is handed to the serial writer before this call suspends, so
  /// a newer save requested afterwards on the main actor cannot overtake it.
  ///
  /// Cancellation is linearized at writer queue admission. If the task is
  /// already cancelled, or the cancellation handler reaches the batch before
  /// the queue does, nothing is written and no pending companion draft is
  /// settled. Once the queue has taken ownership, a later cancellation is
  /// ignored: the caller receives the transaction's real outcome and a
  /// successful batch still settles the drafts it owns.
  static func commitAsync(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    meetings: [Meeting]?
  ) async throws {
    try Task.checkCancellation()
    let revisions = dataWriteRevisions(for: writes.map(\.key) + removals)
    let admission = MeetingArchiveCancellationGate()
    try await awaitMeetingBatchAdmission(writes: writes, removing: removals,
                                         meetings: meetings, admission: admission)
    settleDataWrites(revisions)
  }

  /// Runs admission on the calling main actor, so the writer enqueue happens
  /// synchronously before the caller can suspend and let a newer save submit.
  /// The continuation inherits that caller isolation and its result type is
  /// explicit, so admission cancellation stays a plain `CancellationError` at
  /// the queue boundary; the SQLite work and cancellation handler stay outside
  /// the main actor.
  private static func awaitMeetingBatchAdmission(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    meetings: [Meeting]?,
    admission: MeetingArchiveCancellationGate
  ) async throws -> Void {
    try await withTaskCancellationHandler(operation: {
      try await withCheckedThrowingContinuation {
        (continuation: CheckedContinuation<Void, Error>) in
        // This enqueue is synchronous on the main actor, so a save requested
        // after this call cannot reach the serial writer first.
        queue.async {
          guard admission.admit() else {
            continuation.resume(throwing: CancellationError())
            return
          }
          do {
            try commitMeetingsLocked(writes: writes, removing: removals, expecting: [],
                                     meetings: meetings)
            continuation.resume()
          } catch {
            continuation.resume(throwing: error)
          }
        }
      }
    }, onCancel: {
      admission.cancelBeforeAdmission()
    }, isolation: MainActor.shared)
  }

  /// Runs inside the writer queue, so the diff base cannot be replaced between
  /// choosing what to write and writing it.
  nonisolated static func commitMeetingsLocked(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    expecting expected: [(key: String, data: Data?)],
    meetings: [Meeting]?,
    prepared: [UUID: Data] = [:],
    timingLabel: String? = nil,
    timestampPolicy: RecordLedgerTimestampPolicy = .changeTime
  ) throws {
    // A load that failed closes the writer, not only the screen: a queued save
    // must not rebuild an archive whose damage was just detected.
    guard !meetingLoadFailed else { throw MeetingArchive.Failure.unreadable }
    var documents = writes
    var removals = removals
    var expected = expected
    var meetingLedger: RecordMeetingLedgerInput?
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
        let ownTimes = meetings.map { meeting in
          (id: meeting.id, timestamp: meeting.updatedAt ?? meeting.createdAt)
        }
        meetingLedger = timestampPolicy == .recordTime
          ? RecordMeetingLedgerInput(initial: [], changed: [], removed: [],
                                     presentIDs: Set(meetings.map(\.id)), recordTime: ownTimes)
          : RecordMeetingLedgerInput(initial: ownTimes, changed: [], removed: [],
                                     presentIDs: Set(meetings.map(\.id)))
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
        let previous = meetingBase ?? []
        var previousByID: [UUID: Meeting] = [:]
        previousByID.reserveCapacity(previous.count)
        for record in previous { previousByID[record.id] = record }
        var changed: [UUID] = []
        for record in meetings {
          guard let stored = previousByID[record.id] else {
            changed.append(record.id)
            continue
          }
          if stored != record { changed.append(record.id) }
        }
        let present = Set(meetings.map(\.id))
        let removed = previous.map(\.id).filter { !present.contains($0) }
        if timestampPolicy == .recordTime {
          meetingLedger = RecordMeetingLedgerInput(
            initial: [], changed: [], removed: removed, presentIDs: present,
            recordTime: meetings.map { meeting in
              (id: meeting.id, timestamp: meeting.updatedAt ?? meeting.createdAt)
            }
          )
        } else {
          meetingLedger = RecordMeetingLedgerInput(
            initial: [], changed: changed, removed: removed, presentIDs: present
          )
        }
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
    let writeStartedAt = Date()
    let landed = try commitDocumentsLocked(
      writes: documents, removing: removals, expecting: expected, meetingLedger: meetingLedger,
      timestampPolicy: timestampPolicy
    )
    #if canImport(UIKit)
    if let timingLabel {
      RecordStore.recordTiming(timingLabel, phase: "SQLite書込", startedAt: writeStartedAt)
    }
    #endif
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

  /// Reads the rows that survive a partially damaged archive, off the caller's
  /// turn. It deliberately does not use `loadMeetings`: recovery must not move
  /// the diff base, clear the write protection latch or touch the stored bytes.
  /// Cancellation observed before the answer is returned stops it, so a caller
  /// never publishes a read it no longer wants.
  static func recoverableMeetingArchive() async throws -> [Meeting] {
    try Task.checkCancellation()
    let records = try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<[Meeting], Error>) in
      queue.async {
        do {
          continuation.resume(returning: try MeetingArchive.recoverableRecords(in: LocalStore.shared))
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
    try Task.checkCancellation()
    return records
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

/// The single meeting point between a cancelled task and its queued batch.
/// Whoever reaches the flag first decides the outcome: the cancellation handler
/// records that admission never happened, while the writer queue marks the
/// batch as admitted before touching the archive. A cancellation after
/// admission is deliberately ignored, because the transaction may already be
/// partway through.
private final class MeetingArchiveCancellationGate: @unchecked Sendable {
  // 0 waiting, 1 cancelled, 2 admitted. The writer and the cancellation handler
  // meet under one lock, so only one of them can decide the batch's fate.
  private let state = Mutex<Int>(0)

  func cancelBeforeAdmission() {
    state.withLock { state in
      if state == 0 { state = 1 }
    }
  }

  /// Returns false only when cancellation was observed before the writer took
  /// ownership. A batch that reaches this first owns the transaction.
  func admit() -> Bool {
    state.withLock { state in
      guard state != 1 else { return false }
      state = 2
      return true
    }
  }
}
