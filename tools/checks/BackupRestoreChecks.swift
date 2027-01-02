import Foundation
import SQLite3
import Darwin

@main
struct BackupRestoreChecks {
  static func manifestBounds(in package: URL, originalJSON: Data, meeting: Meeting, exportRoot: URL) throws {
    let file = package.appendingPathComponent(BackupPackage.manifestName)
    let handle = try FileHandle(forWritingTo: file)
    try handle.truncate(atOffset: UInt64(BackupPackage.maximumManifestBytes + 1))
    try handle.close()
    do { _ = try BackupPackage.read(from: package); preconditionFailure("Oversized manifest was loaded") }
    catch BackupPackage.BackupError.manifestTooLarge {}
    try originalJSON.write(to: file, options: .atomic)
    let boundary = package.appendingPathComponent("bounded.bin")
    for size in [31, 32, 33] {
      let bytes = Data(repeating: 0x20, count: size)
      try bytes.write(to: boundary, options: .atomic)
      if size <= 32 {
        let read = try BackupPackageFile.read("bounded.bin", in: package, maximumBytes: 32)
        precondition(read == bytes)
      } else {
        do { _ = try BackupPackageFile.read("bounded.bin", in: package, maximumBytes: 32); preconditionFailure() }
        catch BackupPackage.BackupError.manifestTooLarge {}
      }
    }
    let fifo = package.appendingPathComponent("pipe.bin")
    precondition(mkfifo(fifo.path, 0o600) == 0)
    do { _ = try BackupPackageFile.read("pipe.bin", in: package, maximumBytes: 32); preconditionFailure() }
    catch BackupPackage.BackupError.unreadable {}
    try FileManager.default.removeItem(at: fifo)
    let link = package.appendingPathComponent("link.bin")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: boundary)
    do { _ = try BackupPackageFile.read("link.bin", in: package, maximumBytes: 32); preconditionFailure() }
    catch BackupPackage.BackupError.unreadable {}
    try FileManager.default.removeItem(at: link)
    try FileManager.default.removeItem(at: boundary)
    let existing = try FileManager.default.contentsOfDirectory(atPath: exportRoot.path).sorted()
    var huge = meeting
    huge.notes = String(repeating: "x", count: BackupPackage.maximumManifestBytes + 1)
    do {
      _ = try BackupPackage.write(meetings: [huge], spaces: [], tasks: [], lifeLogEntries: [], people: [], aiHistory: [], into: exportRoot)
      preconditionFailure("Exporter made a package the reader cannot accept")
    } catch BackupPackage.BackupError.manifestTooLarge {}
    let remaining = try FileManager.default.contentsOfDirectory(atPath: exportRoot.path).sorted()
    let preserved = try Data(contentsOf: file)
    precondition(remaining == existing && preserved == originalJSON)
    print("PASS backup manifest: sparse 64 MiB+1 refusal, exact small reader boundary, FIFO/symlink refusal, oversized export cleanup and original package preservation")
  }

  enum FixtureFailure: Error { case rejected }

  @MainActor static func main() async throws {
    let fm = FileManager.default
    try fm.createDirectory(at: FixtureFiles.root, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: FixtureFiles.root) }
    let input = FixtureFiles.root.appendingPathComponent("input")
    try fm.createDirectory(at: input, withIntermediateDirectories: true)
    try fm.createDirectory(at: ProjectSourceFiles.directory, withIntermediateDirectories: true)
    try fm.createDirectory(at: MediaFiles.directory, withIntermediateDirectories: true)
    try fm.createDirectory(at: MediaFiles.photosDirectory, withIntermediateDirectories: true)
    try await TeamSharePackageChecks.run()

    let docx = try Data(contentsOf: URL(fileURLWithPath: "docs/fixtures/ask-ai-artifacts/generated.docx"))
    let pptx = try Data(contentsOf: URL(fileURLWithPath: "docs/fixtures/ask-ai-artifacts/generated.pptx"))
    let audio = Data("fixture audio, never played".utf8)
    let photo = Data("fixture image, never displayed".utf8)
    let workspaceFiles = ["template.docx": docx, "template.pptx": pptx, "artifact.pptx": pptx, "older.pptx": pptx, "source.txt": Data("根拠の本文".utf8)]
    for (name, data) in workspaceFiles { try data.write(to: ProjectSourceFiles.resolve(name)!) }
    try audio.write(to: MediaFiles.directory.appendingPathComponent("audio.m4a"))
    try photo.write(to: MediaFiles.photosDirectory.appendingPathComponent("photo.jpg"))
    var meeting = Meeting(id: UUID(), title: "Fixture", createdAt: .now, duration: 1, source: .recording,
      status: .ready, summary: "Fixture summary", keyPoints: [], decisions: [], openQuestions: [], transcript: [],
      spaceID: nil, audioURL: MediaFiles.resolve("audio.m4a"))
    meeting.photoFileNames = ["photo.jpg"]
    let segment = TranscriptSegment(id: UUID(), speaker: "話者1", speakerIsCertain: true, timestamp: 0,
      text: "担当者は次回の確認後に決めます。")
    meeting.transcript = [segment]
    let version = TemplateSummary.snapshot(record: meeting, templateID: "market.regular",
      preferences: SummaryPreferences(), modelInfo: "backup fixture",
      knowledge: .init(selectedProfileIDs: ["market.regular"], facts: [
        .init(id: "f1", category: .owner, content: segment.text, status: .pending,
          sourceReferences: [.init(sourceSegmentID: segment.id.uuidString, quote: segment.text)], origin: .user)
      ], coverage: [.init(aspect: "予算", status: .notMentioned)]), reconciledUserEdits: true)
    meeting.summaryVersions = [version]
    meeting.activeSummaryVersionID = version.id

    var project = MemoraSpace()
    project.symbol = "folder.smartphone"
    project.tone = "ha"
    var person = Person(id: UUID(), name: "検証用の人物", note: "直した役割", contactIdentifier: nil)
    person.memo = "自分だけのメモ"
    person.hiddenTopics = ["予算"]
    person.topicNames = ["直す時間": "直す時間を先に取る"]
    let now = Date.now
    var memory = AIMemory(id: UUID(), text: "簡潔な文章を好む", origin: .told, createdAt: now,
      semantic: .init(type: .style, value: "簡潔な文章を好む", sourceReference: "settings", observedAt: now, updatedAt: now, validFrom: now))
    memory = memory.edited(text: "結論から簡潔に書く", status: .current, kind: .style, sensitivity: .standard, predicate: "文章", workspaceID: nil)
    var draft = MailDraft(recipients: [], subject: "会議のフォローアップ", body: "決定事項を共有します。", cc: ["fixture@example.com"])
    draft.personIDs = [person.id]; draft.projectID = project.id; draft.recordIDs = [meeting.id]
    let template = CompanyTemplate(name: "会社書式", format: .docx, fileReference: "template.docx", projectID: project.id,
      analysis: try CompanyTemplateEngine.analyze(docx, format: .docx))
    let powerpointTemplate = CompanyTemplate(name: "PowerPointの計測", format: .pptx, fileReference: "template.pptx", projectID: project.id,
      analysis: try CompanyTemplateEngine.analyze(pptx, format: .pptx))
    var document = MemoraDocument(title: "提案資料", kind: .slides, slides: [DocumentSlide(title: "概要", bullets: ["架空の内容"])], spaceID: project.id)
    document.artifactFileReference = "artifact.pptx"; document.artifactFormat = "PPTX"
    document.contentRevision = 2; document.artifactRevision = 1
    document.companyTemplateID = powerpointTemplate.id; document.companyTemplateVersion = powerpointTemplate.version
    document.artifactHistory = [.init(fileReference: "older.pptx", format: .pptx, contentRevision: 0,
      companyTemplateID: powerpointTemplate.id, companyTemplateVersion: powerpointTemplate.version)]
    document.presentationPlan = PresentationPlan(purpose: "判断を支援", audience: "会議の参加者", decision: "次の確認事項",
      assumptions: ["架空データ"], storyline: [.init(slideID: document.slides[0].id, claim: "概要を共有する", evidence: ["会議"], unconfirmed: ["実機検証"])])
    document.sourceRecordIDs = [meeting.id]
    var source = ProjectSource(projectID: project.id, kind: .note, title: "根拠", extractedTextReference: "source.txt")
    let attachment = ProjectSource(projectID: project.id, kind: .pdf, title: "添付", extractedTextReference: "source.txt")
    source.attachedSourceIDs = [attachment.id]
    let artifactProvenance = ArtifactProvenance(sourceMessageID: UUID(), records: [
      .init(target: .person(person.id), fingerprint: String(repeating: "a", count: 64)),
      .init(target: .journal(UUID()), fingerprint: String(repeating: "b", count: 64)),
      .init(target: .task(UUID()), fingerprint: String(repeating: "c", count: 64))],
      projectSources: [.init(id: source.id, projectID: project.id, fingerprint: String(repeating: "d", count: 64))])
    document.provenance = artifactProvenance; draft.provenance = artifactProvenance
    let sessionID = UUID()
    let episode = AIEpisode(id: UUID(), sessionID: sessionID, date: now, topic: "提案書", objective: "資料作成", summary: "会社書式を確認した", personIDs: [person.id], projectIDs: [project.id], recordIDs: [meeting.id], documentIDs: [document.id])
    let history = AIConversationEntry(id: UUID(), question: "前回の提案書", answer: "保存しました", scopeLabel: "すべて", createdAt: now, episode: episode)
    var skill = MemoraSkill.breadthSkills[0]
    skill.id = "custom-" + UUID().uuidString
    let knowledgeEvidence = KnowledgeEvidence(
      sourceType: .meeting, sourceID: meeting.id, excerpt: "予算は500万円",
      sourceFingerprint: "r1", sourceRevision: "r1", recordedAt: now,
      extractionVersion: KnowledgeLayer.extractionVersion)
    var knowledgeItem = KnowledgeItem(
      kind: .decision, subjectKey: "topic:予算:decision", subject: "予算",
      currentValue: "予算は500万円", status: .active, reviewState: .confirmed,
      origin: .summaryExtraction, createdAt: now, updatedAt: now,
      effectiveAt: now, evidenceIDs: [knowledgeEvidence.id], sourceIDs: [meeting.id])
    knowledgeItem.revision = 3
    let knowledge = KnowledgeSnapshot(items: [knowledgeItem], evidence: [knowledgeEvidence])
    var journalEntry = LifeLogEntry()
    journalEntry.promptQuestion = "よかったことは？"
    let keptQuotes = ["fixture-day": JournalKeptQuote(meetingID: meeting.id, timestamp: 0, text: "残した言葉")]
    let package = try BackupPackage.write(meetings: [meeting], spaces: [project], tasks: [], lifeLogEntries: [journalEntry], people: [person], aiHistory: [history], aiMemories: [memory], mailDrafts: [draft], companyTemplates: [template, powerpointTemplate], documents: [document], projectSources: [source, attachment], customSkills: [skill], keptQuotes: keptQuotes, knowledge: knowledge, into: input)
    let summaryRoundtrip = try BackupPackage.read(from: package).meetings[0]
    let knowledgeRoundtrip = try BackupPackage.readKnowledge(from: package)
    precondition(knowledgeRoundtrip == knowledge.sanitized(),
      "knowledge and its confirmation must survive the backup")
    precondition(knowledgeRoundtrip.items.first?.reviewState == .confirmed)
    precondition(summaryRoundtrip.summaryVersions == meeting.summaryVersions)
    precondition(summaryRoundtrip.activeSummaryVersionID == version.id)
    precondition(summaryRoundtrip.summaryVersions[0].sourceFingerprint == SummaryEvidence.fingerprint([segment]))

    let manifest = try BackupPackage.read(from: package)
    precondition(manifest.aiMemories == [memory] && manifest.mailDrafts == [draft] && manifest.companyTemplates == [template, powerpointTemplate])
    precondition(manifest.people == [person], "the person's memo, edited topic names and hidden topics must survive backup serialization")
    precondition(manifest.spaces.first?.symbol == "folder.smartphone",
      "the chosen folder symbol must survive backup serialization")
    precondition(manifest.spaces.first?.tone == "ha",
      "the chosen folder colour must survive backup serialization")
    precondition(manifest.documents == [document] && manifest.aiHistory.first?.episode == episode)
    precondition(manifest.customSkills?.first?.category == skill.category)
    precondition(manifest.customSkills?.first?.examplePrompts == skill.examplePrompts)
    precondition(manifest.customSkills?.first?.outputDescription == skill.outputDescription)
    precondition(manifest.keptQuotes == keptQuotes,
      "words kept from daily reviews must survive backup serialization")
    precondition(manifest.lifeLogEntries.first?.promptQuestion == "よかったことは？",
      "a saved reflection answer keeps the question it answered")
    precondition(manifest.projectSources?.first { $0.id == source.id }?.attachedSourceIDs == [attachment.id],
      "attachment link must survive the backup manifest")
    for (name, bytes) in workspaceFiles {
      let restored = try Data(contentsOf: package.appendingPathComponent("workspace/" + name))
      precondition(restored == bytes)
    }
    let manifestURL = package.appendingPathComponent(BackupPackage.manifestName)
    let originalJSON = try Data(contentsOf: manifestURL)
    try manifestBounds(in: package, originalJSON: originalJSON, meeting: meeting, exportRoot: input)
    var json = try JSONSerialization.jsonObject(with: originalJSON) as! [String: Any]
    for key in ["aiMemories", "mailDrafts", "companyTemplates", "documents", "projectSources", "projectChats", "customSkills", "skillSelections", "webResearchReports", "keptQuotes"] { json.removeValue(forKey: key) }
    json["version"] = 1
    var oldHistory = json["aiHistory"] as! [[String: Any]]
    for index in oldHistory.indices { oldHistory[index].removeValue(forKey: "episode") }
    json["aiHistory"] = oldHistory
    if var oldEntries = json["lifeLogEntries"] as? [[String: Any]] {
      for index in oldEntries.indices { oldEntries[index].removeValue(forKey: "promptQuestion") }
      json["lifeLogEntries"] = oldEntries
    }
    try JSONSerialization.data(withJSONObject: json).write(to: manifestURL, options: .atomic)
    let legacy = try BackupPackage.read(from: package)
    precondition(legacy.aiMemories == nil && legacy.mailDrafts == nil && legacy.companyTemplates == nil && legacy.documents == nil && legacy.aiHistory.first?.episode == nil && legacy.keptQuotes == nil && legacy.lifeLogEntries.first?.promptQuestion == nil)
    try originalJSON.write(to: manifestURL, options: .atomic)

    var invalid = manifest
    invalid.companyTemplates?[1].analysis.presentation?.widthEMU = -1
    try reject(invalid, in: package)
    invalid = manifest; invalid.companyTemplates?[1].analysis.presentation?.masters.append(powerpointTemplate.analysis.presentation!.masters[0])
    try reject(invalid, in: package)
    invalid = manifest
    invalid.documents = [document, document]
    try reject(invalid, in: package)
    invalid = manifest; invalid.mailDrafts?[0].recipients = Array(repeating: "fixture@example.com", count: 101)
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].artifactFileReference = "../escape.pptx"
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].contentRevision = -1
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].artifactRevision = 3
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].companyTemplateVersion = 0
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].companyTemplateID = nil
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].artifactHistory?[0].fileReference = "../older.pptx"
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].artifactHistory?.append(document.artifactHistory![0])
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].artifactHistory?[0].contentRevision = 3
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].presentationPlan?.storyline[0].slideID = UUID()
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].presentationPlan?.assumptions = Array(repeating: "過大入力", count: 21)
    try reject(invalid, in: package)
    invalid = manifest; invalid.documents?[0].provenance?.records.append(artifactProvenance.records[0])
    try reject(invalid, in: package)
    invalid = manifest; invalid.mailDrafts?[0].provenance?.workspaceID = "foreign"
    try reject(invalid, in: package)
    try originalJSON.write(to: manifestURL, options: .atomic)

    // A valid leaf beneath a linked directory must not be accepted as package data.
    let folder = package.appendingPathComponent("workspace")
    let moved = package.appendingPathComponent("held-workspace")
    try fm.moveItem(at: folder, to: moved)
    try fm.createSymbolicLink(at: folder, withDestinationURL: moved)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try fm.removeItem(at: folder); try fm.moveItem(at: moved, to: folder)
    let heldManifest = package.appendingPathComponent("held-manifest")
    try fm.moveItem(at: manifestURL, to: heldManifest)
    try fm.createSymbolicLink(at: manifestURL, withDestinationURL: heldManifest)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try fm.removeItem(at: manifestURL); try fm.moveItem(at: heldManifest, to: manifestURL)

    try Data("{broken".utf8).write(to: manifestURL, options: .atomic)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try originalJSON.write(to: manifestURL, options: .atomic)
    let artifactURL = folder.appendingPathComponent("artifact.pptx")
    try fm.removeItem(at: artifactURL)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try pptx.write(to: artifactURL)
    let historicalURL = folder.appendingPathComponent("older.pptx")
    try fm.removeItem(at: historicalURL)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try pptx.write(to: historicalURL)
    let largeURL = folder.appendingPathComponent("oversize.docx")
    fm.createFile(atPath: largeURL.path, contents: nil)
    let largeHandle = try FileHandle(forWritingTo: largeURL)
    try largeHandle.truncate(atOffset: UInt64(ProjectSourceFiles.maximumFileBytes + 1)); try largeHandle.close()
    invalid = manifest; invalid.documents?[0].artifactFileReference = "oversize.docx"
    try reject(invalid, in: package)
    try fm.removeItem(at: largeURL)
    let mediaFolder = package.appendingPathComponent("media")
    let heldMedia = package.appendingPathComponent("held-media")
    try fm.moveItem(at: mediaFolder, to: heldMedia)
    try fm.createSymbolicLink(at: mediaFolder, withDestinationURL: heldMedia)
    try expectFailure { _ = try BackupPackage.read(from: package) }
    try fm.removeItem(at: mediaFolder); try fm.moveItem(at: heldMedia, to: mediaFolder)

    // Clear only this isolated destination, simulating a fresh app container.
    for name in workspaceFiles.keys { try fm.removeItem(at: ProjectSourceFiles.resolve(name)!) }
    try fm.removeItem(at: MediaFiles.directory)
    try fm.removeItem(at: MediaFiles.photosDirectory)
    MediaFiles.refusedProtection = MediaFiles.photosDirectory
    do {
      try await BackupRestoreTransaction.restore(from: package) { _ in preconditionFailure("Unprotected media restore committed") }
      preconditionFailure("Media folder protection failure was ignored")
    } catch BackupPackage.BackupError.mediaInstallFailed(let names) {
      precondition(names == [MediaFiles.photosDirectory.lastPathComponent])
    }
    MediaFiles.refusedProtection = nil
    precondition(emptyDestinations())
    // Actually restore the pre-feature package, rather than only decoding its JSON.
    try JSONSerialization.data(withJSONObject: json).write(to: manifestURL, options: .atomic)
    var legacyCommitted = false
    try await BackupRestoreTransaction.restore(from: package) { value in
      precondition(value.aiMemories == nil && value.companyTemplates == nil && value.mailDrafts == nil)
      precondition(value.projectSources == nil, "older packages without sources must decode as absent")
      legacyCommitted = true
    }
    precondition(legacyCommitted)
    precondition(MediaFiles.protectedDirectories == [MediaFiles.directory.path, MediaFiles.photosDirectory.path])
    let legacyAudio = try Data(contentsOf: MediaFiles.directory.appendingPathComponent("audio.m4a"))
    let legacyPhoto = try Data(contentsOf: MediaFiles.photosDirectory.appendingPathComponent("photo.jpg"))
    precondition(legacyAudio == audio && legacyPhoto == photo)
    BackupPackage.removeInstalledMedia([("audio.m4a", true), ("photo.jpg", false)])
    try originalJSON.write(to: manifestURL, options: .atomic)
    precondition(emptyDestinations())

    let storeURL = FixtureFiles.root.appendingPathComponent("records.sqlite")
    let store = LocalStore(fileURL: storeURL)
    try store.prepare()
    try store.write("unrelated", data: Data("keep".utf8))
    var db: OpaquePointer?
    precondition(sqlite3_open(storeURL.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    precondition(sqlite3_exec(db, "CREATE TRIGGER reject_fixture BEFORE INSERT ON documents WHEN NEW.key = 'mail' BEGIN SELECT RAISE(ABORT, 'fixture'); END;", nil, nil, nil) == SQLITE_OK)
    do {
      try await BackupRestoreTransaction.restore(from: package) { value in
        try store.applyBatch(writes: try writes(value), removing: [])
      }
      preconditionFailure("SQLite failure was reported as success")
    } catch {}
    precondition(emptyDestinations())
    if case .missing = store.readOutcome("memories") {} else { preconditionFailure("Partial records committed") }
    if case .data(let bytes) = store.readOutcome("unrelated") { precondition(bytes == Data("keep".utf8)) } else { preconditionFailure() }
    precondition(sqlite3_exec(db, "DROP TRIGGER reject_fixture;", nil, nil, nil) == SQLITE_OK)

    do {
      try await BackupRestoreTransaction.restore(from: package) { _ in throw FixtureFailure.rejected }
      preconditionFailure("Changed workspace/record gate accepted")
    } catch FixtureFailure.rejected {}
    precondition(emptyDestinations())
    let cancelled = Task { @MainActor in
      withUnsafeCurrentTask { $0?.cancel() }
      try await BackupRestoreTransaction.restore(from: package) { _ in preconditionFailure("Cancelled restore committed") }
    }
    do { try await cancelled.value; preconditionFailure("Cancellation ignored") } catch is CancellationError {}
    precondition(emptyDestinations())

    // Hold the main actor until preparation has installed files. A cancelled parent
    // must roll them back before its commit callback can run.
    var preparationStarted = false
    let stagedCancellation = Task { @MainActor in
      preparationStarted = true
      try await BackupRestoreTransaction.restore(from: package) { _ in preconditionFailure("Cancelled prepared restore committed") }
    }
    while !preparationStarted { await Task.yield() }
    let deadline = Date().addingTimeInterval(5)
    while !fm.fileExists(atPath: ProjectSourceFiles.resolve("template.docx")!.path) && Date() < deadline { usleep(1_000) }
    precondition(fm.fileExists(atPath: ProjectSourceFiles.resolve("template.docx")!.path), "Preparation never reached its suspended commit")
    stagedCancellation.cancel()
    do { try await stagedCancellation.value; preconditionFailure("Prepared cancellation ignored") } catch is CancellationError {}
    precondition(emptyDestinations())

    // Sorted installation encounters a later conflict; earlier copies must be taken back.
    let conflict = ProjectSourceFiles.resolve("template.docx")!
    try Data("existing bytes".utf8).write(to: conflict)
    do {
      try await BackupRestoreTransaction.restore(from: package) { _ in preconditionFailure("Conflict committed") }
      preconditionFailure("Conflict ignored")
    } catch BackupPackage.BackupError.mediaConflict {}
    let existing = try Data(contentsOf: conflict)
    precondition(existing == Data("existing bytes".utf8))
    precondition(!fm.fileExists(atPath: ProjectSourceFiles.resolve("artifact.pptx")!.path))
    precondition(!fm.fileExists(atPath: MediaFiles.directory.appendingPathComponent("audio.m4a").path))
    try fm.removeItem(at: conflict)

    try await BackupRestoreTransaction.restore(from: package) { value in
      try store.applyBatch(writes: try writes(value), removing: [])
    }
    let reopened = LocalStore(fileURL: storeURL); try reopened.prepare()
    let memories = try JSONDecoder().decode([AIMemory].self, from: read(reopened, "memories"))
    let drafts = try JSONDecoder().decode([MailDraft].self, from: read(reopened, "mail"))
    let templates = try JSONDecoder().decode([CompanyTemplate].self, from: read(reopened, "templates"))
    let documents = try JSONDecoder().decode([MemoraDocument].self, from: read(reopened, "documents"))
    let people = try JSONDecoder().decode([Person].self, from: read(reopened, "memoraPeople"))
    precondition(memories == [memory] && drafts == [draft] && templates == [template, powerpointTemplate] && documents == [document])
    precondition(people == [person], "restored people keep the memo, edited names and removed topics")
    for (name, bytes) in workspaceFiles {
      let restored = try Data(contentsOf: ProjectSourceFiles.resolve(name)!)
      precondition(restored == bytes)
    }
    let restoredAudio = try Data(contentsOf: MediaFiles.directory.appendingPathComponent("audio.m4a"))
    precondition(restoredAudio == audio)
    try checkSegmentOriginals(meeting, into: input)
    try await encryptionChecks()
    print("BackupRestoreChecks: passed (production package/restore + real SQLite, new metadata/files roundtrip, protected destination gate, legacy restore, duplicate documents, recipient limits, truncated/missing/oversize, traversal/symlinks, DB rollback, cancellation/gate, conflict preserves bytes, reopen, encrypted password/chunk/tamper/cleanup checks; isolated fixtures only)")
  }

  @MainActor static func encryptionChecks() async throws {
    let fm = FileManager.default
    BackupSecureStorage.cleanupStale()
    let root = FixtureFiles.root.appendingPathComponent("encryption", isDirectory: true)
    let input = root.appendingPathComponent("input", isDirectory: true)
    let tamperRoot = root.appendingPathComponent("tamper", isDirectory: true)
    try fm.createDirectory(at: input, withIntermediateDirectories: true)
    try fm.createDirectory(at: tamperRoot, withIntermediateDirectories: true)
    for folder in [MediaFiles.directory, MediaFiles.photosDirectory, ProjectSourceFiles.directory] {
      try? fm.removeItem(at: folder)
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    defer {
      try? fm.removeItem(at: root)
      BackupSecureStorage.cleanupStale()
    }
    let audioBytes = Data(repeating: 0x5A, count: 2_500_000)
    let photoBytes = Data("SECRET_PHOTO_BYTES".utf8)
    let workspaceBytes = Data("SECRET_WORKSPACE_BODY".utf8)
    let audioName = "secret-audio.m4a"
    let photoName = "secret-photo.jpg"
    let workspaceName = "secret-source.txt"
    try audioBytes.write(to: MediaFiles.directory.appendingPathComponent(audioName))
    try photoBytes.write(to: MediaFiles.photosDirectory.appendingPathComponent(photoName))
    try workspaceBytes.write(to: ProjectSourceFiles.directory.appendingPathComponent(workspaceName))
    var meeting = Meeting(id: UUID(), title: "SECRET_TITLE_123", createdAt: .now, duration: 1,
      source: .recording, status: .ready, summary: "SECRET_SUMMARY_456", keyPoints: [],
      decisions: [], openQuestions: [], transcript: [], spaceID: nil,
      audioURL: MediaFiles.resolve(audioName))
    meeting.photoFileNames = [photoName]
    meeting.notes = "SECRET_NOTES_789"
    let source = ProjectSource(projectID: nil, kind: .pdf, title: "SECRET_SOURCE_TITLE",
      extractedTextReference: workspaceName)
    let person = Person(id: UUID(), name: "SECRET_PERSON_NAME", note: "SECRET_PERSON_NOTE",
      contactIdentifier: nil)
    var document = MemoraDocument(title: "SECRET_DOC_TITLE", kind: .document)
    document.markdown = "SECRET_DOC_BODY"
    let password = "correct horse battery staple"
    let package = try BackupPackage.write(meetings: [meeting], spaces: [], tasks: [],
      lifeLogEntries: [], people: [person], aiHistory: [], documents: [document],
      projectSources: [source], password: password, into: input)
    let packageFiles = try fm.contentsOfDirectory(atPath: package.path)
    precondition(packageFiles == [BackupPackage.encryptedFileName],
                 "encrypted package must expose only its fixed container file")
    let encryptedFile = package.appendingPathComponent(BackupPackage.encryptedFileName)
    let encryptedBytes = try Data(contentsOf: encryptedFile)
    for secret in ["SECRET_TITLE_123", "SECRET_SUMMARY_456", "SECRET_NOTES_789",
                   "SECRET_SOURCE_TITLE", "SECRET_DOC_TITLE", "SECRET_DOC_BODY",
                   "SECRET_PERSON_NAME", "SECRET_PERSON_NOTE", "SECRET_WORKSPACE_BODY",
                   "SECRET_PHOTO_BYTES", audioName, photoName, workspaceName,
                   "manifest.json", "knowledge.json"] {
      precondition(encryptedBytes.range(of: Data(secret.utf8)) == nil,
                   "plaintext leaked into encrypted package: \(secret)")
    }
    let leftover = (try? fm.contentsOfDirectory(atPath: BackupSecureStorage.root.path)) ?? []
    precondition(leftover.isEmpty, "pre-encryption plaintext package was not removed: \(leftover)")

    // Encrypted detection and the passwordRequired fallback both route to the
    // password screen; an unreadable detection falls back to a restore attempt
    // so a provider-backed encrypted package still reaches that screen.
    let detectedKind = try await BackupPackage.accessKind(at: package)
    precondition(detectedKind == .encrypted)
    precondition(BackupRestoreFlow.action(for: detectedKind) == .requestPassword)
    do {
      _ = try BackupPackage.read(from: package)
      preconditionFailure("Encrypted package opened without a password")
    } catch {
      precondition(BackupRestoreFlow.action(after: error) == .requestPassword,
                   "passwordRequired must open the password screen")
    }
    let plainForKind = try BackupPackage.write(meetings: [meeting], spaces: [], tasks: [],
      lifeLogEntries: [], people: [], aiHistory: [], into: input)
    let plainKind = try await BackupPackage.accessKind(at: plainForKind)
    precondition(plainKind == .plain)
    precondition(BackupRestoreFlow.action(for: plainKind) == .restoreWithoutPassword)
    let missingFolder = root.appendingPathComponent("missing-package", isDirectory: true)
    do {
      _ = try await BackupPackage.accessKind(at: missingFolder)
      preconditionFailure("Missing package was classified")
    } catch BackupPackage.BackupError.unreadable {
      precondition(BackupRestoreFlow.action(after: BackupPackage.BackupError.unreadable) == .restoreWithoutPassword,
                   "unreadable detection must still attempt restore/password flow")
    }
    precondition(BackupRestoreFlow.action(after: BackupPackage.BackupError.downloadUnavailable) == .fail)

    let manifest = try BackupPackage.read(from: package, password: password)
    precondition(manifest.meetings.first?.title == "SECRET_TITLE_123")
    precondition(manifest.projectSources?.first?.title == "SECRET_SOURCE_TITLE")
    precondition(manifest.documents?.first?.title == "SECRET_DOC_TITLE")
    precondition(manifest.people.first?.name == "SECRET_PERSON_NAME")
    do {
      _ = try BackupPackage.read(from: package)
      preconditionFailure("Encrypted package opened without a password")
    } catch BackupPackage.BackupError.passwordRequired {}
    do {
      _ = try BackupPackage.read(from: package, password: "wrong password")
      preconditionFailure("Wrong password opened an encrypted package")
    } catch BackupPackage.BackupError.incorrectPasswordOrCorrupt {}

    for folder in [MediaFiles.directory, MediaFiles.photosDirectory, ProjectSourceFiles.directory] {
      try? fm.removeItem(at: folder)
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    var restoredManifest: BackupPackage.Manifest?
    try await BackupRestoreTransaction.restore(from: package, password: password) { value, _ in
      restoredManifest = value
    }
    precondition(restoredManifest?.meetings.first?.title == "SECRET_TITLE_123")
    let restoredAudioBytes = try Data(contentsOf: MediaFiles.directory.appendingPathComponent(audioName))
    let restoredPhotoBytes = try Data(contentsOf: MediaFiles.photosDirectory.appendingPathComponent(photoName))
    let restoredWorkspaceBytes = try Data(contentsOf: ProjectSourceFiles.directory.appendingPathComponent(workspaceName))
    precondition(restoredAudioBytes == audioBytes)
    precondition(restoredPhotoBytes == photoBytes)
    precondition(restoredWorkspaceBytes == workspaceBytes)
    precondition((try? fm.contentsOfDirectory(atPath: BackupSecureStorage.root.path))?.isEmpty ?? true,
                 "decrypted temporary package was not removed")

    // Existing data must stay untouched for every rejected encrypted restore.
    try Data("KEEP_AUDIO".utf8).write(to: MediaFiles.directory.appendingPathComponent(audioName))
    try Data("KEEP_PHOTO".utf8).write(to: MediaFiles.photosDirectory.appendingPathComponent(photoName))
    try Data("KEEP_WORKSPACE".utf8).write(to: ProjectSourceFiles.directory.appendingPathComponent(workspaceName))
    func snapshot() throws -> [String: Data] {
      var values: [String: Data] = [:]
      for (label, folder) in [("audio", MediaFiles.directory), ("photo", MediaFiles.photosDirectory),
                              ("workspace", ProjectSourceFiles.directory)] {
        for name in try fm.contentsOfDirectory(atPath: folder.path).sorted() {
          values["\(label)/\(name)"] = try Data(contentsOf: folder.appendingPathComponent(name))
        }
      }
      return values
    }
    let before = try snapshot()
    func rejected(_ candidate: URL, password candidatePassword: String, label: String) async throws {
      var committed = false
      do {
        try await BackupRestoreTransaction.restore(from: candidate, password: candidatePassword) { _, _ in
          committed = true
        }
        preconditionFailure("\(label) restore succeeded")
      } catch is CancellationError {
        preconditionFailure("\(label) restore cancelled unexpectedly")
      } catch {
        precondition(!committed, "\(label) restore committed before failing")
        let after = try snapshot()
        precondition(after == before, "\(label) changed existing files")
        precondition((try? fm.contentsOfDirectory(atPath: BackupSecureStorage.root.path))?.isEmpty ?? true,
                     "\(label) left decrypted temporary files")
      }
    }
    try await rejected(package, password: "wrong password", label: "wrong password")
    try await rejected(package, password: "", label: "missing password")

    func frames(of file: URL) throws -> (header: Data, frames: [Data]) {
      let data = try Data(contentsOf: file)
      let headerSize = 46
      guard data.count >= headerSize else { throw BackupPackage.BackupError.unreadable }
      let header = data.subdata(in: 0..<headerSize)
      var offset = headerSize
      var frames: [Data] = []
      while offset < data.count {
        guard offset + 16 <= data.count else { throw BackupPackage.BackupError.unreadable }
        let length = Int(data[offset + 12]) << 24 | Int(data[offset + 13]) << 16
          | Int(data[offset + 14]) << 8 | Int(data[offset + 15])
        let end = offset + 16 + length
        guard length >= 16, end <= data.count else { throw BackupPackage.BackupError.unreadable }
        frames.append(data.subdata(in: offset..<end))
        offset = end
      }
      return (header, frames)
    }
    func tampered(_ name: String, header: Data, frames: [Data]) throws -> URL {
      let folder = tamperRoot.appendingPathComponent(name, isDirectory: true)
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
      var bytes = header
      for frame in frames { bytes.append(frame) }
      let file = folder.appendingPathComponent(BackupPackage.encryptedFileName)
      try bytes.write(to: file, options: .atomic)
      return folder
    }
    let original = try frames(of: encryptedFile)
    precondition(original.frames.count >= 4, "large audio must split into multiple chunks")
    var flipped = encryptedBytes
    flipped[flipped.count - 1] ^= 0x01
    let flipFolder = tamperRoot.appendingPathComponent("flip", isDirectory: true)
    try fm.createDirectory(at: flipFolder, withIntermediateDirectories: true)
    try flipped.write(to: flipFolder.appendingPathComponent(BackupPackage.encryptedFileName))
    try await rejected(flipFolder, password: password, label: "one-byte tamper")

    var swapped = original.frames
    swapped.swapAt(0, 1)
    try await rejected(try tampered("swap", header: original.header, frames: swapped),
                       password: password, label: "chunk reorder")
    var missing = original.frames
    missing.remove(at: 2)
    try await rejected(try tampered("missing", header: original.header, frames: missing),
                       password: password, label: "missing chunk")
    try await rejected(try tampered("truncated", header: original.header, frames: Array(original.frames.dropLast())),
                       password: password, label: "truncated tail")
    var cut = original.frames
    let last = cut.removeLast()
    cut.append(last.dropLast(5))
    try await rejected(try tampered("cut", header: original.header, frames: cut),
                       password: password, label: "cut final frame")

    // A chunk taken from a different encrypted package (different random salt)
    // cannot be substituted even with the same password.
    let otherPackage = try BackupPackage.write(meetings: [], spaces: [], tasks: [], lifeLogEntries: [],
      people: [], aiHistory: [], password: password, into: input)
    let other = try frames(of: otherPackage.appendingPathComponent(BackupPackage.encryptedFileName))
    var replaced = original.frames
    replaced[0] = other.frames[0]
    try await rejected(try tampered("replaced", header: original.header, frames: replaced),
                       password: password, label: "other-file chunk replacement")

    // NFC and NFD forms of the same password derive the same key and restore.
    let composed = "がぎぐげごぱすわーど"
    let decomposed = composed.decomposedStringWithCanonicalMapping
    precondition(Array(composed.unicodeScalars) != Array(decomposed.unicodeScalars))
    precondition(Array(BackupEncryption.normalizedPassword(decomposed).unicodeScalars) == Array(composed.unicodeScalars))
    var unicodeMeeting = Meeting(id: UUID(), title: "NFC_TITLE", createdAt: .now, duration: 1,
      source: .recording, status: .ready, summary: "", keyPoints: [], decisions: [],
      openQuestions: [], transcript: [], spaceID: nil, audioURL: nil)
    unicodeMeeting.notes = "NFC_NOTES"
    let unicodePackage = try BackupPackage.write(meetings: [unicodeMeeting], spaces: [], tasks: [],
      lifeLogEntries: [], people: [], aiHistory: [], password: composed, into: input)
    var unicodeRestored = false
    try await BackupRestoreTransaction.restore(from: unicodePackage, password: decomposed) { value, _ in
      unicodeRestored = value.meetings.first?.title == "NFC_TITLE" && value.meetings.first?.notes == "NFC_NOTES"
    }
    precondition(unicodeRestored, "NFD password did not restore an NFC-password package")

    // New passwords need eight characters, while restoring an older package
    // with a short password keeps working.
    precondition(!BackupEncryption.isAcceptableNewPassword("1234567"))
    precondition(BackupEncryption.isAcceptableNewPassword("12345678"))
    do {
      _ = try BackupPackage.write(meetings: [unicodeMeeting], spaces: [], tasks: [], lifeLogEntries: [],
        people: [], aiHistory: [], password: "short", into: input)
      preconditionFailure("Short new password accepted")
    } catch BackupPackage.BackupError.passwordTooShort {}
    let plainForLegacy = try BackupPackage.write(meetings: [unicodeMeeting], spaces: [], tasks: [],
      lifeLogEntries: [], people: [], aiHistory: [], into: input)
    func encryptedFolder(_ name: String, password value: String) throws -> URL {
      let folder = root.appendingPathComponent(name, isDirectory: true)
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
      try BackupEncryption.encryptPackage(at: plainForLegacy,
        to: folder.appendingPathComponent(BackupPackage.encryptedFileName), password: value)
      return folder
    }
    let asciiLegacy = try encryptedFolder("legacy-ascii", password: "legacy-ascii-123")
    var asciiRestored = false
    try await BackupRestoreTransaction.restore(from: asciiLegacy, password: "legacy-ascii-123") { value, _ in
      asciiRestored = value.meetings.first?.title == "NFC_TITLE"
    }
    precondition(asciiRestored, "pre-normalization ASCII-password backup did not restore")
    let shortLegacy = try encryptedFolder("legacy-short", password: "abc")
    var shortRestored = false
    try await BackupRestoreTransaction.restore(from: shortLegacy, password: "abc") { value, _ in
      shortRestored = value.meetings.first?.title == "NFC_TITLE"
    }
    precondition(shortRestored, "restore imposed a new-password length limit on an old package")
    var oldPlainRestored = false
    try await BackupRestoreTransaction.restore(from: plainForLegacy) { value in
      oldPlainRestored = value.meetings.first?.title == "NFC_TITLE"
    }
    precondition(oldPlainRestored, "old unencrypted backup did not restore")

    // Temporary work stays in one protected location; launch cleanup removes
    // stale and legacy app folders but never an active shared export or
    // unrelated temporary files.
    let session = try BackupSecureStorage.makeSession()
    let excluded = try session.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
    precondition(excluded == true, "temporary backup workspace must be excluded from backup")
    try Data("stale".utf8).write(to: session.appendingPathComponent("leftover"))
    BackupSecureStorage.releaseSession(session)
    let active = try BackupSecureStorage.makeRetainedSession()
    let activePackage = active.appendingPathComponent("Memora-Backup-active", isDirectory: true)
    try fm.createDirectory(at: activePackage, withIntermediateDirectories: true)
    try Data("shared".utf8).write(to: activePackage.appendingPathComponent("manifest.json"))
    let stale = BackupSecureStorage.root.appendingPathComponent("stale-session", isDirectory: true)
    try fm.createDirectory(at: stale, withIntermediateDirectories: true)
    try Data("stale".utf8).write(to: stale.appendingPathComponent("leftover"))
    let legacy = fm.temporaryDirectory.appendingPathComponent("MemoraRestore-legacy-check", isDirectory: true)
    try fm.createDirectory(at: legacy, withIntermediateDirectories: true)
    let legacyWorkspace = fm.temporaryDirectory.appendingPathComponent("MemoraWorkspaceRestore-legacy-check", isDirectory: true)
    try fm.createDirectory(at: legacyWorkspace, withIntermediateDirectories: true)
    let unrelated = fm.temporaryDirectory.appendingPathComponent("UnrelatedTemp-\(UUID().uuidString)", isDirectory: true)
    try fm.createDirectory(at: unrelated, withIntermediateDirectories: true)
    try Data("keep".utf8).write(to: unrelated.appendingPathComponent("keep.txt"))
    BackupSecureStorage.cleanupStale()
    precondition(fm.fileExists(atPath: activePackage.appendingPathComponent("manifest.json").path),
                 "active shared export was removed by launch cleanup")
    precondition(fm.fileExists(atPath: unrelated.appendingPathComponent("keep.txt").path),
                 "unrelated temporary file was removed by launch cleanup")
    precondition(!fm.fileExists(atPath: stale.path),
                 "stale temporary backup files must be removed on launch")
    precondition(!fm.fileExists(atPath: legacy.path),
                 "legacy restore temporary folder must be removed on launch")
    precondition(!fm.fileExists(atPath: legacyWorkspace.path),
                 "legacy workspace restore temporary folder must be removed on launch")
    BackupSecureStorage.removeExportPackage(activePackage)
    precondition(!fm.fileExists(atPath: active.path), "released export session was not removed")
    BackupSecureStorage.cleanupStale()
    precondition(!fm.fileExists(atPath: BackupSecureStorage.root.path),
                 "temporary backup workspace must be removed when no session is active")
    try? fm.removeItem(at: unrelated)
    print("PASS: password-encrypted package roundtrip, hidden names/content, wrong password/corrupt/tamper/reorder/missing/truncation/replacement refusal, existing data unchanged, encrypted detection/password-required flow, NFC/NFD and legacy ASCII/short-password/plain restore, temporary workspace protection and active-safe cleanup")
  }

  static func checkSegmentOriginals(_ original: Meeting, into input: URL) throws {
    let fm = FileManager.default
    var meeting = original
    meeting.photoFileNames = nil
    meeting.originalAudioFileNames = ["part-0.m4a", "part-1.m4a", "part-0.m4a"]
    meeting.recordingAudioManifest = .init(recordingID: meeting.id, sampleRate: 44_100, parts: [
      .init(fileName: "part-0.m4a", frameOffset: 0, frameCount: 44_100, state: .finalized),
      .init(fileName: "part-1.m4a", frameOffset: 44_100, frameCount: 44_100, state: .finalized)
    ])
    let parts = ["part-0.m4a": Data("original zero".utf8), "part-1.m4a": Data("original one".utf8)]
    for (name, bytes) in parts { try bytes.write(to: MediaFiles.resolve(name)!) }
    let package = try BackupPackage.write(meetings: [meeting], spaces: [], tasks: [], lifeLogEntries: [], people: [], aiHistory: [], into: input)
    let manifest = try BackupPackage.read(from: package)
    precondition(manifest.version == 3 && Set(manifest.audioFileNames) == ["audio.m4a", "part-0.m4a", "part-1.m4a"])
    precondition(manifest.meetings[0].originalAudioFileNames == meeting.originalAudioFileNames)
    precondition(manifest.meetings[0].recordingAudioManifest == meeting.recordingAudioManifest)
    var invalid = manifest
    invalid.version = 2
    try reject(invalid, in: package)
    invalid = manifest; invalid.audioFileNames.removeAll { $0 == "part-1.m4a" }
    try reject(invalid, in: package)
    invalid = manifest; invalid.meetings[0].originalAudioFileNames = ["../escape.m4a"]
    try reject(invalid, in: package)
    invalid = manifest; invalid.meetings[0].recordingAudioManifest?.recordingID = UUID()
    try reject(invalid, in: package)
    invalid = manifest; invalid.meetings[0].recordingAudioManifest?.parts[1].frameOffset += 1
    try reject(invalid, in: package)
    for name in ["../escape.m4a", "/tmp/escape.m4a", "missing.m4a"] {
      var invalidMeeting = meeting
      invalidMeeting.recordingAudioManifest = nil
      invalidMeeting.originalAudioFileNames = [name]
      try expectFailure {
        _ = try BackupPackage.write(meetings: [invalidMeeting], spaces: [], tasks: [], lifeLogEntries: [], people: [], aiHistory: [], into: input)
      }
    }
    let link = MediaFiles.resolve("part-link.m4a")!
    var missingPrimary = meeting
    missingPrimary.audioURL = nil
    missingPrimary.rawAudioReference = MediaFiles.directory.appendingPathComponent("missing-primary.m4a").path
    missingPrimary.originalAudioFileNames = []
    missingPrimary.recordingAudioManifest = nil
    do {
      _ = try BackupPackage.write(meetings: [missingPrimary], spaces: [], tasks: [], lifeLogEntries: [], people: [], aiHistory: [], into: input)
      preconditionFailure("Unresolved original reference silently omitted")
    } catch BackupPackage.BackupError.missingSource(let names) {
      precondition(names == ["missing-primary.m4a"])
    }
    try fm.createSymbolicLink(at: link, withDestinationURL: MediaFiles.resolve("part-0.m4a")!)
    var linked = meeting; linked.originalAudioFileNames = ["part-link.m4a"]; linked.recordingAudioManifest = nil
    try expectFailure { _ = try BackupPackage.write(meetings: [linked], spaces: [], tasks: [], lifeLogEntries: [], people: [], aiHistory: [], into: input) }
    try fm.removeItem(at: link)
    for name in manifest.audioFileNames { try fm.removeItem(at: MediaFiles.resolve(name)!) }
    let installed = try BackupPackage.install(mediaFrom: package, manifest: manifest)
    for (name, bytes) in parts {
      let restored = try Data(contentsOf: MediaFiles.resolve(name)!)
      precondition(restored == bytes)
    }
    precondition(installed.count == 3)
    precondition(manifest.audioFileNames.allSatisfy { MediaFiles.protectedRecordings.contains($0) },
      "Restored audio must be raised to complete protection")
    BackupPackage.removeInstalledMedia(installed)
    print("PASS: v3 original audio package roundtrip/install, deduplication, missing/unsafe/link originals refused; v1/v2 remain supported")
  }

  static func writes(_ value: BackupPackage.Manifest) throws -> [(key: String, data: Data)] {
    [("memories", try JSONEncoder().encode(value.aiMemories)), ("mail", try JSONEncoder().encode(value.mailDrafts)),
     ("templates", try JSONEncoder().encode(value.companyTemplates)), ("documents", try JSONEncoder().encode(value.documents)),
     ("memoraPeople", try JSONEncoder().encode(value.people))]
  }
  static func read(_ store: LocalStore, _ key: String) -> Data {
    guard case .data(let data) = store.readOutcome(key) else { preconditionFailure("Missing restored key") }; return data
  }
  static func reject(_ manifest: BackupPackage.Manifest, in package: URL) throws {
    let url = package.appendingPathComponent(BackupPackage.manifestName)
    let original = try Data(contentsOf: url)
    defer { try? original.write(to: url, options: .atomic) }
    try JSONEncoder().encode(manifest).write(to: url, options: .atomic)
    try expectFailure { _ = try BackupPackage.read(from: package) }
  }
  static func expectFailure(_ operation: () throws -> Void) throws {
    do { try operation() } catch { return }
    preconditionFailure("Invalid backup accepted")
  }
  static func emptyDestinations() -> Bool {
    [ProjectSourceFiles.directory, MediaFiles.directory, MediaFiles.photosDirectory].allSatisfy {
      ((try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? []).isEmpty
    }
  }
}

// Unrelated record shapes, summary UI helpers and container locations are fixtures.
// Meeting codecs, package validation, installation, cancellation and SQLite are production.
enum FixtureFiles { static let root = FileManager.default.temporaryDirectory.appendingPathComponent("MemoraBackupChecks-\(UUID())") }
enum SummaryPreviewCache { static func preview(for id: UUID, summary: String, build: (String) -> String) -> String { build(summary) } }
enum MarkdownBlockParser {
  static func hasBlockStructure(_ text: String) -> Bool { false }
  static func overview(of text: String) -> String { text }
}
struct MemoraSpace: Hashable, Codable { var id = UUID(); var symbol: String?; var tone: String? }
struct MemoraTask: Hashable, Codable { var id = UUID(); var meetingID: UUID?; var title = "共有タスク" }
struct LifeLogEntry: Hashable, Codable {
  var id = UUID()
  var photoFileName: String?
  var meetingID: UUID?
  var latitude: Double?
  var longitude: Double?
  var locationName: String?
  var personIDs: [UUID] = []
  var promptQuestion: String?
}
struct ProjectChatThread: Codable { var id = UUID(); var projectID: UUID? }
enum MediaFiles {
  static var directory: URL { FixtureFiles.root.appendingPathComponent("audio") }
  static var photosDirectory: URL { FixtureFiles.root.appendingPathComponent("photos") }
  static var refusedProtection: URL?
  static var protectedDirectories: Set<String> = []
  static func prepareProtectedDirectory(at folder: URL) -> Bool {
    guard folder.path != refusedProtection?.path else { return false }
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      protectedDirectories.insert(folder.path)
      return true
    } catch { return false }
  }
  static func isPlainName(_ name: String) -> Bool { !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains("\\") && !name.contains("\0") }
  static func reference(for url: URL) -> String? { isPlainName(url.lastPathComponent) && url.deletingLastPathComponent() == directory ? url.lastPathComponent : nil }
  static func resolve(_ name: String) -> URL? { isPlainName(name) ? directory.appendingPathComponent(name) : nil }
  static var protectedRecordings: [String] = []
  @discardableResult
  static func protectFinalizedRecordings(_ names: [String]) -> Bool {
    protectedRecordings.append(contentsOf: names)
    return names.allSatisfy { resolve($0) != nil }
  }
  static func photoURL(_ name: String) -> URL? { isPlainName(name) ? photosDirectory.appendingPathComponent(name) : nil }
  static func requiredPhotoFiles(for name: String) -> [String] { [name] }
  static func regenerablePhotoFiles(for name: String) -> [String] { [] }
  static var permitsFixturePhotoWrite = false
  static func writePhoto(_ data: Data) -> String? {
    precondition(permitsFixturePhotoWrite, "No photo migration during backup read")
    let name = "migrated-\(UUID()).jpg"
    do { try data.write(to: photosDirectory.appendingPathComponent(name)); return name }
    catch { return nil }
  }
  @discardableResult static func deletePhoto(_ name: String) -> Bool { preconditionFailure("No photo migration during backup read") }
}
enum ProjectSourceFiles {
  static var directory: URL { FixtureFiles.root.appendingPathComponent("workspace") }
  static let maximumFileBytes = 50 * 1024 * 1024
  static let maximumStorageBytes = 500 * 1024 * 1024
  enum Failure: Error { case capacity }
  static func resolve(_ name: String) -> URL? { MediaFiles.isPlainName(name) ? directory.appendingPathComponent(name) : nil }
}
