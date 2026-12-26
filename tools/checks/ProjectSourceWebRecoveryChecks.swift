import Foundation
import SQLite3

@main
struct ProjectSourceWebRecoveryChecks {
  static let notice = "処理が途中で止まりました。資料は残っています。自動では再開しません。必要なら、もう一度お試しください。"
  static var response: WebSourceHTTPDecoder.Response {
    .init(status: 200, headers: ["content-type": "text/html"],
      body: Data("<html><title>架空の出典</title><p>保存するfixture本文</p></html>".utf8))
  }
  static var fetcher: WebSourceFetcher {
    WebSourceFetcher(resolve: { _ in ["93.184.215.14"] }, transfer: { _ in response })
  }
  static var metadataResponse: WebSourceHTTPDecoder.Response {
    .init(status: 200, headers: ["content-type": "text/html"],
      body: Data("<html><head><title>会員限定の記事</title></head><body><div class=\"login-wall\"><h1>ログインが必要です</h1><p>SECRET LOGIN</p></div></body></html>".utf8))
  }
  static var metadataFetcher: WebSourceFetcher {
    WebSourceFetcher(resolve: { _ in ["93.184.215.14"] }, transfer: { _ in metadataResponse })
  }

  @MainActor static func main() async throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try FileManager.default.createDirectory(at: ProjectSourceFiles.directory, withIntermediateDirectories: true)
    try await webPaths(root)
    try await metadataOnly(root)
    for write in [false, true] {
      for change in 0..<14 { try await race(root, write: write, change: change) }
    }
    try await replacement(root)
    try await cancellation(root)
    try await rollback(root)
    try await recovery(root)
    try await pendingRecovery(root)
    print("ProjectSourceWebRecoveryChecks: passed (production fetch orchestration/client/text extraction/file/SQLite reopen; metadata-only unavailable persistence without a text write, retained prior body, 28 suspended-response/write races, replacement ownership, cancellation, SQL rollback/retry, orphaned-status recovery and failed recovery save; DNS/HTTP payload and model state are fixtures, no network)")
  }

  @MainActor static func fixture(_ root: URL, _ name: String) throws -> (MemoraModel, UUID) {
    let model = try MemoraModel(storeURL: root.appendingPathComponent("\(name).sqlite"))
    let project = MemoraSpace(id: UUID(), name: "架空のWeb保存先", symbol: "folder")
    model.spaces = [project]
    var source = ProjectSource(projectID: project.id, kind: .web, title: "元のタイトル",
      originalURL: URL(string: "https://example.com/fixture")!)
    source.processingStatus = .unavailable
    precondition(model.storeProjectSource(source))
    return (model, source.id)
  }

  @MainActor static func webPaths(_ root: URL) async throws {
    let (model, id) = try fixture(root, "web-success")
    expect(await model.fetchProjectWebSource(id, fetcher: fetcher))
    let saved = model.source(id: id)!
    precondition(saved.processingStatus == .ready && saved.textCoverage == .partial && !saved.privacy.allowsCloudAI)
    precondition(saved.title == "架空の出典" && saved.metadata?["webFinalURL"] == "https://example.com/fixture")
    expect(try ProjectSourceTextReader.read(saved.extractedTextReference!).first?.text == "保存するfixture本文")
    expect(try reload(model) == model.projectSources)
    var shared = saved
    shared.id = UUID()
    precondition(model.storeProjectSource(shared))
    expect(await model.fetchProjectWebSource(id, fetcher: fetcher))
    expect(try ProjectSourceTextReader.read(shared.extractedTextReference!).first?.text == "保存するfixture本文")
    let old = model.source(id: id)!
    let offline = WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in throw WebSourceFailure.timeout })
    expect(await !model.fetchProjectWebSource(id, fetcher: offline))
    precondition(model.source(id: id)!.extractedTextReference == old.extractedTextReference && model.source(id: id)!.canProvideText)
    precondition(model.source(id: id)!.errorInformation?.contains("以前に取得した本文") == true)
    expect(try reload(model) == model.projectSources)
    let refused = WebSourceFetcher(resolve: { _ in preconditionFailure("Refused fetch resolved a host") })
    for state in 0..<4 {
      let (guarded, guardedID) = try fixture(root, "guard-\(state)")
      switch state {
      case 0: guarded.currentTeamID = "unconfigured"
      case 1: guarded.isRestoring = true
      case 2: guarded.isStoreProtected = true
      default: guarded.spaces = []
      }
      expect(await !guarded.fetchProjectWebSource(guardedID, fetcher: refused))
      precondition(guarded.projectWebFetchJobs.isEmpty && guarded.projectSourceProcessingIDs.isEmpty)
    }
  }

  @MainActor static func metadataOnly(_ root: URL) async throws {
    let (model, id) = try fixture(root, "metadata-only")
    let original = model.source(id: id)!
    var fetching = original
    fetching.processingStatus = .processing
    precondition(model.storeProjectSource(fetching))
    let before = try files()
    expect(await model.fetchProjectWebSource(id, fetcher: metadataFetcher, writeText: { _ in
      preconditionFailure("Metadata-only fetch wrote a text file")
    }))
    let saved = model.source(id: id)!
    precondition(saved.processingStatus == .unavailable && saved.extractedTextReference == nil && saved.textCoverage == nil)
    precondition(saved.title == "会員限定の記事" && saved.originalURL == original.originalURL)
    precondition(saved.metadata?["webFinalURL"] == "https://example.com/fixture")
    precondition(saved.metadata?["webDomain"] == "example.com")
    precondition(saved.metadata?["webFetchedAt"] != nil && saved.errorInformation?.contains("タイトル") == true)
    expect(try files() == before)
    expect(try reload(model) == model.projectSources)

    let (previous, previousID) = try fixture(root, "metadata-only-retained")
    expect(await previous.fetchProjectWebSource(previousID, fetcher: fetcher))
    let old = previous.source(id: previousID)!
    var refreshing = old
    refreshing.processingStatus = .processing
    precondition(previous.storeProjectSource(refreshing))
    let oldFiles = try files()
    expect(await previous.fetchProjectWebSource(previousID, fetcher: metadataFetcher, writeText: { _ in
      preconditionFailure("A metadata-only update wrote a text file")
    }))
    let retained = previous.source(id: previousID)!
    precondition(retained.processingStatus == .ready && retained.textCoverage == .partial)
    precondition(retained.extractedTextReference == old.extractedTextReference && retained.canProvideText)
    precondition(retained.errorInformation?.contains("以前に取得した本文") == true)
    precondition(retained.errorInformation?.contains("タイトル") == true)
    expect(try ProjectSourceTextReader.read(retained.extractedTextReference!).first?.text == "保存するfixture本文")
    expect(try files() == oldFiles)
    expect(try reload(previous) == previous.projectSources)
  }

  @MainActor static func race(_ root: URL, write: Bool, change: Int) async throws {
    let (model, id) = try fixture(root, "race-\(write)-\(change)")
    let before = try files()
    let gate = WebRecoveryGate()
    let suspended = WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in
      if write { return response }
      return try await gate.wait()
    })
    let operation = Task { await model.fetchProjectWebSource(id, fetcher: suspended, writeText: { data in
      let reference = try await ProjectSourceFiles.shared.write(data, extension: "json")
      if write { _ = try await gate.wait() }
      return reference
    }) }
    await gate.entered()
    if write { expect(try files().subtracting(before).count == 1) }
    switch change {
    case 0: model.currentTeamID = "other"
    case 1: model.currentTeamID = "other"; model.currentTeamID = nil
    case 2: model.isRestoring = true
    case 3: model.isStoreProtected = true
    case 4: model.spaces = []
    case 5: model.spaces[0].name = "先に更新されたproject"
    case 6: model.projectSources[0].privacy.protect(.personal)
    case 7: model.projectSources[0].projectID = nil
    case 8: model.projectSources[0].title = "先に更新されたタイトル"
    case 9: model.projectSources = []
    case 10: model.projectSources[0].kind = .note
    case 11: model.projectSources[0].metadata = ["new": "変更"]
    case 12: model.projectSources[0].originalURL = URL(string: "https://example.com/replaced")!
    default: model.aiWorkspaceGeneration = UUID()
    }
    let snapshot = model.projectSources
    if (6...12).contains(change) {
      precondition(model.persistNow(snapshot, forKey: MemoraModel.StorageKey.projectSources))
    }
    let durable = try reload(model)
    gate.resume(response)
    expect(await !operation.value)
    precondition(model.projectSources == snapshot && model.projectWebFetchJobs.isEmpty && model.projectSourceProcessingIDs.isEmpty)
    expect(try reload(model) == durable && files() == before)
  }

  @MainActor static func replacement(_ root: URL) async throws {
    let (model, id) = try fixture(root, "replacement")
    let firstGate = WebRecoveryGate(), secondGate = WebRecoveryGate()
    let first = Task { await model.fetchProjectWebSource(id, fetcher: WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in try await firstGate.wait() })) }
    await firstGate.entered()
    model.cancelProjectWebFetches()
    let second = Task { await model.fetchProjectWebSource(id, fetcher: WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in try await secondGate.wait() })) }
    await secondGate.entered()
    let owner = model.projectWebFetchJobs[id]!.id
    firstGate.resume(response)
    expect(await !first.value)
    precondition(model.projectWebFetchJobs[id]?.id == owner && model.projectSourceProcessingIDs.contains(id))
    precondition(model.source(id: id)!.processingStatus == .unavailable)
    secondGate.resume(response)
    expect(await second.value)
    precondition(model.projectWebFetchJobs.isEmpty && model.projectSourceProcessingIDs.isEmpty)
    expect(try reload(model) == model.projectSources)
  }

  @MainActor static func cancellation(_ root: URL) async throws {
    let (model, id) = try fixture(root, "cancel")
    let gate = WebRecoveryGate()
    let operation = Task { await model.fetchProjectWebSource(id, fetcher: WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in try await gate.wait() })) }
    await gate.entered()
    operation.cancel()
    gate.resume(response)
    expect(await !operation.value)
    precondition(model.source(id: id)!.processingStatus == .unavailable && !model.source(id: id)!.canProvideText)
    precondition(model.source(id: id)!.errorInformation?.contains("停止") == true)
    precondition(model.projectWebFetchJobs.isEmpty && model.projectSourceProcessingIDs.isEmpty)
    expect(try reload(model) == model.projectSources)
  }

  @MainActor static func rollback(_ root: URL) async throws {
    let (model, id) = try fixture(root, "rollback")
    let original = model.projectSources
    let before = try files()
    let rejected = WebSourceFetcher(resolve: fetcher.resolve, transfer: { _ in
      try await MainActor.run { try sql("CREATE TRIGGER reject_web BEFORE INSERT ON documents BEGIN SELECT RAISE(ABORT, 'web check'); END;", model.storeURL) }
      return response
    })
    expect(await !model.fetchProjectWebSource(id, fetcher: rejected))
    precondition(model.projectSources == original && model.persistenceFailureMessage != nil)
    expect(try reload(model) == original && files() == before)
    try sql("DROP TRIGGER reject_web;", model.storeURL)
    expect(await model.fetchProjectWebSource(id, fetcher: fetcher))
    expect(try reload(model) == model.projectSources)
  }

  @MainActor static func recovery(_ root: URL) async throws {
    let (model, _) = try fixture(root, "recovery")
    let reference = try await ProjectSourceFiles.shared.write(JSONEncoder().encode([ProjectSourceText(text: "保持する本文")]), extension: "json")
    let originalFile = try await ProjectSourceFiles.shared.write(Data("保持する原本".utf8), extension: "txt")
    let thumbnail = try await ProjectSourceFiles.shared.write(Data([0xff, 0xd8, 0xff, 0xd9]), extension: "jpg")
    let kinds: [ProjectSource.Kind] = [.youtube, .web, .pdf, .image, .document, .audio, .note]
    let states: [ProjectSource.ProcessingStatus] = [.pending, .processing, .ready, .failed, .unavailable]
    model.projectSources = kinds.flatMap { kind in states.map { state in
      var value = ProjectSource(projectID: model.spaces[0].id, kind: kind, title: "保持する名前", originalURL: URL(string: "https://example.com/kept"))
      value.processingStatus = state
      value.localFileReference = originalFile
      value.extractedTextReference = reference
      value.thumbnailReference = thumbnail
      value.textCoverage = .partial
      value.errorInformation = "以前の説明"
      value.metadata = ["youtubeTitle": "保持する動画情報", "kept": "残す"]
      value.privacy.protect(.personal)
      return value
    } }
    precondition(model.persistNow(model.projectSources, forKey: MemoraModel.StorageKey.projectSources))
    let original = model.projectSources
    let active = original.first { $0.kind == .pdf && $0.processingStatus == .processing }!.id
    model.projectSourceProcessingIDs = [active]
    var expected = original
    for index in expected.indices where expected[index].processingStatus == .processing && expected[index].id != active {
      expected[index].processingStatus = expected[index].kind == .youtube ? .unavailable : .failed
      expected[index].errorInformation = notice
    }
    let before = try files()
    precondition(model.recoverInterruptedProjectSources() && model.projectSources == expected)
    expect(try reload(model) == expected && files() == before)
    // An idempotent reconciliation performs no SQL write, even when writes fail.
    try sql("CREATE TRIGGER reject_recovery BEFORE INSERT ON documents BEGIN SELECT RAISE(ABORT, 'recovery check'); END;", model.storeURL)
    precondition(model.recoverInterruptedProjectSources())
    model.projectSourceProcessingIDs = []
    precondition(!model.recoverInterruptedProjectSources() && model.projectSources == expected)
    expect(try reload(model) == expected && files() == before)
    try sql("DROP TRIGGER reject_recovery;", model.storeURL)
    precondition(model.recoverInterruptedProjectSources())
    expected[expected.firstIndex { $0.id == active }!].processingStatus = .failed
    expected[expected.firstIndex { $0.id == active }!].errorInformation = notice
    precondition(model.projectSources == expected)
    expect(try reload(model) == expected && files() == before)
    for state in 0..<3 {
      var orphan = original[1]
      orphan.id = UUID()
      model.projectSources = [orphan]
      if state == 0 { model.currentTeamID = "unconfigured" }
      if state == 1 { model.isRestoring = true }
      if state == 2 { model.isStoreProtected = true }
      precondition(!model.recoverInterruptedProjectSources() && model.projectSources == [orphan])
      model.currentTeamID = nil; model.isRestoring = false; model.isStoreProtected = false
    }
    expect(try files() == before)
    expect(try Data(contentsOf: ProjectSourceFiles.resolve(originalFile)!) == Data("保持する原本".utf8))
    expect(try ProjectSourceTextReader.read(reference).first?.text == "保持する本文")
  }

  @MainActor static func pendingRecovery(_ root: URL) async throws {
    let (model, _) = try fixture(root, "pending-recovery")
    let original = try await ProjectSourceFiles.shared.write(Data("待機中も保持する原本".utf8), extension: "txt")
    var pending = ProjectSource(kind: .document, title: "開始前に中断", localFileReference: original)
    var active = pending
    active.id = UUID()
    var youtube = ProjectSource(kind: .youtube, title: "開始前の動画", originalURL: URL(string: "https://www.youtube.com/watch?v=abcdefghijk"))
    let queued = Task {}
    model.sourcePreparationJobs[active.id] = (UUID(), queued)
    model.projectSources = [pending, active, youtube]
    precondition(model.persistNow(model.projectSources, forKey: MemoraModel.StorageKey.projectSources))
    let before = try files()
    // Ordinary per-stage reconciliation leaves a newly queued source alone.
    precondition(model.recoverInterruptedProjectSources() && model.projectSources == [pending, active, youtube])
    pending.processingStatus = .failed
    pending.errorInformation = notice
    youtube.processingStatus = .unavailable
    youtube.errorInformation = notice
    precondition(model.recoverInterruptedProjectSources(includingPending: true))
    precondition(model.projectSources == [pending, active, youtube])
    expect(try reload(model) == model.projectSources && files() == before)
    model.sourcePreparationJobs = [:]
    try sql("CREATE TRIGGER reject_pending_recovery BEFORE INSERT ON documents BEGIN SELECT RAISE(ABORT, 'pending recovery check'); END;", model.storeURL)
    precondition(!model.recoverInterruptedProjectSources(includingPending: true))
    precondition(model.projectSources == [pending, active, youtube])
    try sql("DROP TRIGGER reject_pending_recovery;", model.storeURL)
    precondition(model.recoverInterruptedProjectSources(includingPending: true))
    active.processingStatus = .failed
    active.errorInformation = notice
    precondition(model.projectSources == [pending, active, youtube])
    expect(try reload(model) == model.projectSources && files() == before)
    expect(try Data(contentsOf: ProjectSourceFiles.resolve(original)!) == Data("待機中も保持する原本".utf8))
    await queued.value
    print("PASS pending source recovery preserves live queue entries and original files, persists retry state after restart, rolls back failed recovery writes")
  }

  static func expect(_ value: Bool) { precondition(value) }
  @MainActor static func reload(_ model: MemoraModel) throws -> [ProjectSource] {
    let store = LocalStore(fileURL: model.storeURL)
    try store.prepare()
    guard case .data(let bytes) = store.readOutcome(MemoraModel.StorageKey.projectSources) else { preconditionFailure("Missing source document") }
    return try JSONDecoder().decode([ProjectSource].self, from: bytes)
  }
  static func files() throws -> Set<String> { Set(try FileManager.default.contentsOfDirectory(atPath: ProjectSourceFiles.directory.path)) }
  static func sql(_ statement: String, _ url: URL) throws {
    var db: OpaquePointer?
    precondition(sqlite3_open(url.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    precondition(sqlite3_exec(db, statement, nil, nil, nil) == SQLITE_OK)
  }
}

@MainActor private final class WebRecoveryGate {
  var continuation: CheckedContinuation<WebSourceHTTPDecoder.Response, Error>?
  func wait() async throws -> WebSourceHTTPDecoder.Response {
    try await withCheckedThrowingContinuation { continuation = $0 }
  }
  func entered() async {
    for _ in 0..<10_000 { if continuation != nil { return }; await Task.yield() }
    preconditionFailure("Web fetch did not reach the suspended boundary")
  }
  func resume(_ value: WebSourceHTTPDecoder.Response) { continuation!.resume(returning: value); continuation = nil }
}
