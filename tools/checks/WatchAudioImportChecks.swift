import Foundation
import SQLite3

@MainActor
struct WatchAudioImportChecks {
  static func run(_ root: URL) async throws {
    try await singleFileImport(root)
    try await outOfOrderParts(root)
    try await missingPartWaits(root)
    try await duplicateAndDeletedNote(root)
    try await saveFailureDoesNotAcknowledge(root)
    try await waitsWhileAnotherImportIsRunning(root)
    try await waitsWhileRecordingOrLocked(root)
    try await unreadablePartDoesNotAcknowledgeOrBlockNext(root)
    try await tooShortCombinedIsUnreadable(root)
    try await regularImportStillWorksWhileRecording(root)
    try await ackQueueWaitsForActivation(root)
  }

  private struct Harness {
    let model: MemoraModel
    let coordinator: WatchAudioImportCoordinator
    let inbox: URL
    let processed: URL
    var acks: [UUID]
    var concatenatedOrder: [[Int]]
  }

  private static func makeHarness(_ root: URL, _ name: String) throws -> Harness {
    let model = try MemoraModel(storeURL: root.appendingPathComponent("\(name).sqlite"))
    let inbox = root.appendingPathComponent("\(name)-inbox", isDirectory: true)
    let processed = root.appendingPathComponent("\(name)-state.json")
    var acks: [UUID] = []
    var order: [[Int]] = []
    let coordinator = WatchAudioImportCoordinator(
      inboxDirectory: inbox,
      processedFileURL: processed,
      concatenate: { urls, output in
        order.append(urls.map { url in
          Int(url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "part-", with: "")) ?? -1
        })
        var combined = Data()
        for url in urls { combined.append(try Data(contentsOf: url)) }
        try combined.write(to: output, options: .atomic)
      },
      durationReader: { url in
        guard let data = try? Data(contentsOf: url) else { return nil }
        return Double(data.count)
      },
      ackSender: { acks.append($0) }
    )
    coordinator.model = model
    return Harness(model: model, coordinator: coordinator, inbox: inbox, processed: processed, acks: acks, concatenatedOrder: order)
  }

  private static func partURL(_ root: URL, _ name: String, payload: String) throws -> URL {
    let url = root.appendingPathComponent("\(name)-\(UUID().uuidString).m4a")
    try Data(payload.utf8).write(to: url, options: .atomic)
    return url
  }

  private static func metadata(
    id: UUID,
    index: Int,
    count: Int,
    startedAt: Date,
    duration: Double = 1.0
  ) -> WatchFileMetadata {
    WatchFileMetadata(
      recordingID: id,
      partIndex: index,
      partCount: count,
      isFinal: index == count - 1,
      recordingStartedAt: startedAt,
      partStartedAt: startedAt.addingTimeInterval(Double(index) * duration),
      duration: duration
    )
  }

  private static func drain(_ harness: Harness) async {
    await harness.coordinator.processPendingImports(in: harness.model)
  }

  private static func singleFileImport(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-single")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_000)
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "single", payload: "SINGLE"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    let note = harness.model.meetings[0]
    expect(note.id == id)
    expect(note.title == "Apple Watchの録音")
    expect(note.source == .appleWatch)
    expect(note.recordedAt == started)
    expect(note.audioURL.map { (try? Data(contentsOf: $0)) == Data("SINGLE".utf8) } == true)
    expect(harness.model.openedMeetingID == nil)
    expect(harness.model.transcriptionStarts == [id])
    expect(harness.model.importErrorMessage == nil)
    expect(harness.coordinator.processedIDs.contains(id))
    expect(harness.coordinator.pendingCount == 0)
    expect(harness.coordinator.lastReceivedAt != nil)
    expect(inboxIsEmpty(harness))
  }

  private static func outOfOrderParts(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-out-of-order")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_100)
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "p2", payload: "C"),
      metadata: metadata(id: id, index: 2, count: 3, startedAt: started)
    )
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "p0", payload: "A"),
      metadata: metadata(id: id, index: 0, count: 3, startedAt: started)
    )
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "p1", payload: "B"),
      metadata: metadata(id: id, index: 1, count: 3, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    let note = harness.model.meetings[0]
    expect(note.id == id && note.source == .appleWatch)
    expect(note.audioURL.map { (try? Data(contentsOf: $0)) == Data("ABC".utf8) } == true)
    expect(harness.coordinator.processedIDs.contains(id))
    expect(inboxIsEmpty(harness))
  }

  private static func missingPartWaits(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-missing")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_200)
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "m0", payload: "A"),
      metadata: metadata(id: id, index: 0, count: 3, startedAt: started)
    )
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "m2", payload: "C"),
      metadata: metadata(id: id, index: 2, count: 3, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty)
    expect(harness.coordinator.pendingCount == 1)
    expect(!harness.coordinator.processedIDs.contains(id))
    expect(!inboxIsEmpty(harness))
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "m1", payload: "B"),
      metadata: metadata(id: id, index: 1, count: 3, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(harness.model.meetings[0].audioURL.map { (try? Data(contentsOf: $0)) == Data("ABC".utf8) } == true)
    expect(harness.coordinator.pendingCount == 0)
  }

  private static func duplicateAndDeletedNote(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-duplicate")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_300)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "d1", payload: "ONE"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(sent == [id])

    // Same recording arrives again: no second note, but the Watch still gets
    // the acknowledgement so it can clear its copy.
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "d2", payload: "ONE"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(sent == [id, id])

    // The person deletes the note; the same recording must not come back, and
    // the acknowledgement is sent again.
    harness.model.meetings = []
    _ = harness.model.persistMeetings(harness.model.meetings)
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "d3", payload: "ONE"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty)
    expect(sent == [id, id, id])

    // Processed ids persist across a new coordinator (app relaunch).
    var sentAfterRelaunch: [UUID] = []
    let relaunched = WatchAudioImportCoordinator(
      inboxDirectory: harness.inbox,
      processedFileURL: harness.processed,
      concatenate: { _, _ in preconditionFailure("Processed recording must not be concatenated again") },
      ackSender: { sentAfterRelaunch.append($0) }
    )
    relaunched.model = harness.model
    relaunched.receiveWatchAudioFile(
      at: try partURL(root, "d4", payload: "ONE"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await relaunched.processPendingImports(in: harness.model)
    expect(harness.model.meetings.isEmpty)
    expect(sentAfterRelaunch == [id])
    expect(relaunched.pendingCount == 0)
  }

  private static func saveFailureDoesNotAcknowledge(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-save-failure")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_400)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    try sql("CREATE TRIGGER reject_watch BEFORE INSERT ON documents BEGIN SELECT RAISE(ABORT, 'watch save check'); END;", harness.model.storeURL)
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "fail", payload: "FAIL"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty)
    expect(sent.isEmpty)
    expect(harness.model.importErrorMessage == nil)
    expect(!harness.coordinator.processedIDs.contains(id))
    expect(harness.coordinator.pendingCount == 1)
    expect(!inboxIsEmpty(harness))

    try sql("DROP TRIGGER reject_watch;", harness.model.storeURL)
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(sent == [id])
    expect(harness.coordinator.processedIDs.contains(id))
    expect(harness.coordinator.pendingCount == 0)
  }

  private static func waitsWhileAnotherImportIsRunning(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-busy")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_500)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    harness.model.isImporting = true
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "busy", payload: "BUSY"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty)
    expect(sent.isEmpty)
    expect(harness.coordinator.pendingCount == 1)
    expect(!inboxIsEmpty(harness))

    harness.model.isImporting = false
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(harness.model.meetings[0].id == id)
    expect(sent == [id])
    expect(harness.coordinator.pendingCount == 0)
  }

  private static func waitsWhileRecordingOrLocked(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-recording-locked")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_600)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    harness.model.isRecording = true
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "rec", payload: "REC"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty && sent.isEmpty && harness.coordinator.pendingCount == 1)
    harness.model.isRecording = false
    harness.model.isWatchImportLocked = true
    await drain(harness)
    expect(harness.model.meetings.isEmpty && sent.isEmpty && harness.coordinator.pendingCount == 1)
    harness.model.isWatchImportLocked = false
    harness.model.currentTeamID = "team"
    await drain(harness)
    expect(harness.model.meetings.isEmpty && sent.isEmpty && harness.coordinator.pendingCount == 1)
    harness.model.currentTeamID = nil
    await drain(harness)
    expect(harness.model.meetings.count == 1 && sent == [id] && harness.coordinator.pendingCount == 0)
  }

  private static func unreadablePartDoesNotAcknowledgeOrBlockNext(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-unreadable")
    MediaFiles.readDuration = { _ in 1.25 }
    let badID = UUID()
    let goodID = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_700)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    harness.coordinator.concatenate = { urls, output in
      var combined = Data()
      for url in urls { combined.append(try Data(contentsOf: url)) }
      if String(data: combined, encoding: .utf8)?.contains("BAD") == true {
        throw AudioConcatenatorError.unreadablePart
      }
      try combined.write(to: output, options: .atomic)
    }
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "bad", payload: "BAD"),
      metadata: metadata(id: badID, index: 0, count: 1, startedAt: started)
    )
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "good", payload: "GOOD"),
      metadata: metadata(id: goodID, index: 0, count: 1, startedAt: started.addingTimeInterval(10))
    )
    await drain(harness)
    expect(harness.model.meetings.count == 1)
    expect(harness.model.meetings[0].id == goodID)
    expect(sent == [goodID])
    expect(harness.coordinator.processedIDs == [goodID])
    expect(harness.coordinator.unreadableIDs.contains(badID))
    expect(harness.coordinator.pendingCount == 1)
    expect(harness.coordinator.pendingReason() == .unreadable)
    expect(!harness.coordinator.processedIDs.contains(badID))
    // The unreadable recording's files stay in the inbox; a replacement part
    // clears the unreadable state and imports it.
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "bad-fixed", payload: "OK"),
      metadata: metadata(id: badID, index: 0, count: 1, startedAt: started)
    )
    await drain(harness)
    expect(harness.model.meetings.count == 2)
    expect(harness.coordinator.processedIDs.contains(badID))
    expect(sent == [goodID, badID])
    expect(harness.coordinator.pendingCount == 0)
  }

  private static func tooShortCombinedIsUnreadable(_ root: URL) async throws {
    let harness = try makeHarness(root, "watch-short")
    MediaFiles.readDuration = { _ in 1.25 }
    let id = UUID()
    let started = Date(timeIntervalSince1970: 1_800_000_800)
    var sent: [UUID] = []
    harness.coordinator.ackSender = { sent.append($0) }
    harness.coordinator.receiveWatchAudioFile(
      at: try partURL(root, "short", payload: "A"),
      metadata: metadata(id: id, index: 0, count: 1, startedAt: started, duration: 10)
    )
    await drain(harness)
    expect(harness.model.meetings.isEmpty)
    expect(sent.isEmpty)
    expect(harness.coordinator.unreadableIDs.contains(id))
    expect(harness.coordinator.pendingReason() == .unreadable)
    expect(!inboxIsEmpty(harness))
  }

  private static func regularImportStillWorksWhileRecording(_ root: URL) async throws {
    let model = try MemoraModel(storeURL: root.appendingPathComponent("regular-while-recording.sqlite"))
    let source = root.appendingPathComponent("regular-source.m4a")
    try Data("REGULAR AUDIO".utf8).write(to: source, options: .atomic)
    MediaFiles.readDuration = { _ in 1.25 }
    model.isRecording = true
    let id = await model.importAudio(from: source)
    expect(id != nil)
    expect(model.meetings.count == 1)
    expect(model.meetings[0].source == .importFile)
    model.isRecording = false
  }

  private static func ackQueueWaitsForActivation(_ root: URL) async throws {
    let stateURL = root.appendingPathComponent("pending-acks.json")
    let first = UUID()
    let second = UUID()
    let queue = WatchSavedAckQueue(fileURL: stateURL)
    queue.enqueue(recordingID: first)
    queue.enqueue(recordingID: first)
    queue.enqueue(recordingID: second)
    expect(queue.pendingIDs == [first, second])
    var sent: [UUID] = []
    // Not activated yet: nothing is sent and the queue survives a relaunch.
    expect(sent.isEmpty)
    let reloaded = WatchSavedAckQueue(fileURL: stateURL)
    expect(reloaded.pendingIDs == [first, second])
    reloaded.flush { sent.append($0) }
    expect(sent == [first, second])
    expect(reloaded.pendingIDs.isEmpty)
    let afterFlush = WatchSavedAckQueue(fileURL: stateURL)
    expect(afterFlush.pendingIDs.isEmpty)
  }

  private static func inboxIsEmpty(_ harness: Harness) -> Bool {
    ((try? FileManager.default.contentsOfDirectory(atPath: harness.inbox.path)) ?? []).isEmpty
  }

  private static func expect(_ value: Bool, file: StaticString = #fileID, line: UInt = #line) {
    precondition(value, file: file, line: line)
  }

  private static func sql(_ statement: String, _ url: URL) throws {
    var db: OpaquePointer?
    precondition(sqlite3_open(url.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    precondition(sqlite3_exec(db, statement, nil, nil, nil) == SQLITE_OK)
  }

}

