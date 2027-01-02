import Foundation

@main
struct ShareInboxChecks {
  static func main() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("share-check-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let queue = ShareInboxQueue(root: root)
    let project = ShareInboxProject(id: UUID(), name: "長い日本語プロジェクト")
    try await queue.updateProjects([project])
    let projects = try await queue.projects()
    precondition(projects == [project])
    requireRootProtection(root, "root after projects")
    requireProtection(root.appendingPathComponent("projects.json"), "projects.json")
    let id = UUID()
    let draft = try await queue.draft(id)
    let empty = try await queue.requests()
    precondition(empty.isEmpty)
    let fixture = root.appendingPathComponent("original.txt")
    try Data("共有メモ".utf8).write(to: fixture)
    let name = try ShareInboxQueue.stageFile(fixture, in: draft)
    requireWritingProtection(root, "root during draft")
    requireWritingProtection(draft, "draft folder")
    requireWritingProtection(draft.appendingPathComponent(name), "staged file")
    let items = [ShareInboxItem(kind: .link, title: "記事", value: "https://example.com/plan"),
                 ShareInboxItem(kind: .file, title: "原本.txt", value: name),
                 ShareInboxItem(kind: .text, title: "メモ", value: "旅行について相談する")]
    let request = ShareInboxRequest(id: id, projectID: project.id, items: items)
    try await queue.publish(request)
    let published = root.appendingPathComponent(id.uuidString, isDirectory: true)
    requireRootProtection(root, "root after publish")
    requireProtection(published, "published folder")
    requireProtection(published.appendingPathComponent(name), "published file")
    requireProtection(published.appendingPathComponent("manifest.json"), "published manifest")
    let reopened = ShareInboxQueue(root: root)
    let restored = try await reopened.requests()
    precondition(restored == [request])
    let file = try await reopened.file(name, requestID: id)
    let contents = try Data(contentsOf: file)
    precondition(contents == Data("共有メモ".utf8))
    for path in ["../original.txt", "/original.txt", "bad\\file", ".", ""] {
      do { _ = try await queue.file(path, requestID: id); preconditionFailure("unsafe reference") } catch {}
    }
    let escape = file.deletingLastPathComponent().appendingPathComponent("escape.txt")
    try FileManager.default.createSymbolicLink(at: escape, withDestinationURL: fixture)
    do { _ = try await queue.file("escape.txt", requestID: id); preconditionFailure("symlink accepted") } catch {}
    try FileManager.default.removeItem(at: escape)
    let interruptedID = UUID()
    _ = try await queue.draft(interruptedID)
    let afterInterrupt = try await queue.requests()
    precondition(afterInterrupt == [request])
    try await queue.remove(interruptedID, draft: true)
    let invalidID = UUID()
    _ = try await queue.draft(invalidID)
    do {
      try await queue.publish(ShareInboxRequest(id: invalidID, projectID: project.id, items: [ShareInboxItem(kind: .link, title: "不正", value: "file:///secret")]))
      preconditionFailure("unsafe scheme published")
    } catch {}
    try await queue.remove(invalidID, draft: true)
    let oversized = root.appendingPathComponent("large.bin")
    FileManager.default.createFile(atPath: oversized.path, contents: nil)
    let writer = try FileHandle(forWritingTo: oversized)
    try writer.truncate(atOffset: UInt64(ShareInboxQueue.maximumFileBytes + 1))
    try writer.close()
    do { _ = try ShareInboxQueue.stageFile(oversized, in: draft); preconditionFailure("oversized file accepted") } catch {}
    try FileManager.default.removeItem(at: oversized)
    let manyID = UUID()
    _ = try await queue.draft(manyID)
    do {
      let many = (0..<11).map { ShareInboxItem(kind: .text, title: "\($0)", value: "本文") }
      try await queue.publish(ShareInboxRequest(id: manyID, projectID: project.id, items: many))
      preconditionFailure("too many items accepted")
    } catch {}
    try await queue.remove(manyID, draft: true)
    let corruptID = UUID()
    _ = try await queue.draft(corruptID)
    try await queue.publish(ShareInboxRequest(id: corruptID, projectID: project.id, items: [ShareInboxItem(kind: .text, title: "破損テスト", value: "本文")]))
    try Data("broken manifest".utf8).write(to: root.appendingPathComponent(corruptID.uuidString).appendingPathComponent("manifest.json"))
    let inspection = try await queue.inspect()
    precondition(inspection.requests == [request] && inspection.invalidIDs == [corruptID])
    try await queue.remove(corruptID)
    try await queue.remove(id)
    try await queue.remove(id)
    let final = try await queue.requests()
    precondition(final.isEmpty && FileManager.default.fileExists(atPath: fixture.path))
    try await checkPDFAdmission(projectID: project.id)
    try await checkProtectionFailureAndConcurrency(project: project)
    print("ShareInboxChecks: passed (atomic publication, reopen, file bytes, interrupted drafts, unsafe paths, symlinks, scheme rejection, targeted cleanup, bounded large-PDF admission and revalidation, post-publish protection failure keeps content and retries, concurrent shares both survive, vanished folder during inspection is skipped, other partial drafts untouched)")
  }

  static func checkPDFAdmission(projectID: UUID) async throws {
    let workspace = FileManager.default.temporaryDirectory.appendingPathComponent("share-pdf-check-" + UUID().uuidString)
    let root = workspace.appendingPathComponent("queue")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: workspace) }
    let queue = ShareInboxQueue(root: root)
    let input = workspace.appendingPathComponent("provider-temporary-file")
    try sparseFile(input, bytes: ShareInboxQueue.maximumFileBytes + 1, pdf: true)
    let id = UUID(), draft = try await queue.draft(id)
    let name = try ShareInboxQueue.stageFile(input, in: draft, preferredExtension: "bin")
    precondition(name.hasSuffix(".pdf"), "Magic-identified PDF must not depend on the provider filename")
    let request = ShareInboxRequest(id: id, projectID: projectID, items: [.init(kind: .file, title: "PDF", value: name)])
    try await queue.publish(request)
    let reopened = ShareInboxQueue(root: root)
    let requests = try await reopened.requests()
    precondition(requests == [request])
    let staged = try await reopened.file(name, requestID: id)
    let writer = try FileHandle(forWritingTo: staged)
    try writer.write(contentsOf: Data("FAKE!".utf8))
    try writer.close()
    do { _ = try await reopened.file(name, requestID: id); preconditionFailure("Changed PDF magic accepted") } catch {}
    let inspected = try await reopened.inspect()
    precondition(inspected.requests.isEmpty && inspected.invalidIDs == [id])
    try await queue.remove(id)

    let fake = workspace.appendingPathComponent("fake.pdf")
    try sparseFile(fake, bytes: ShareInboxQueue.maximumFileBytes + 1, pdf: false)
    let fakeID = UUID(), fakeDraft = try await queue.draft(fakeID)
    do { _ = try ShareInboxQueue.stageFile(fake, in: fakeDraft); preconditionFailure("Extension-only PDF accepted") } catch {}
    let fakeFiles = try FileManager.default.contentsOfDirectory(atPath: fakeDraft.path)
    precondition(fakeFiles.isEmpty)
    try await queue.remove(fakeID, draft: true)

    // Sparse fixtures exercise admission limits without allocating huge Data buffers.
    let limitID = UUID(), limitDraft = try await queue.draft(limitID)
    try sparseFile(limitDraft.appendingPathComponent("limit.pdf"), bytes: ShareInboxQueue.maximumPDFBytes, pdf: true)
    let limitRequest = ShareInboxRequest(id: limitID, projectID: projectID, items: [.init(kind: .file, title: "Limit", value: "limit.pdf")])
    try await queue.publish(limitRequest)
    _ = try await queue.file("limit.pdf", requestID: limitID)
    try await queue.remove(limitID)

    let overID = UUID(), overDraft = try await queue.draft(overID)
    try sparseFile(overDraft.appendingPathComponent("over.pdf"), bytes: ShareInboxQueue.maximumPDFBytes + 1, pdf: true)
    do {
      try await queue.publish(.init(id: overID, projectID: projectID, items: [.init(kind: .file, title: "Over", value: "over.pdf")]))
      preconditionFailure("Oversized PDF accepted")
    } catch {}
    try await queue.remove(overID, draft: true)

    let combinedID = UUID(), combinedDraft = try await queue.draft(combinedID)
    try sparseFile(combinedDraft.appendingPathComponent("a.pdf"), bytes: 300 * 1024 * 1024, pdf: true)
    try sparseFile(combinedDraft.appendingPathComponent("b.pdf"), bytes: 201 * 1024 * 1024, pdf: true)
    do {
      try await queue.publish(.init(id: combinedID, projectID: projectID, items: [
        .init(kind: .file, title: "A", value: "a.pdf"), .init(kind: .file, title: "B", value: "b.pdf")]))
      preconditionFailure("Combined PDF budget exceeded")
    } catch {}
    try await queue.remove(combinedID, draft: true)

    let ordinaryID = UUID(), ordinaryDraft = try await queue.draft(ordinaryID)
    for name in ["a.bin", "b.bin", "c.bin"] {
      try sparseFile(ordinaryDraft.appendingPathComponent(name), bytes: 40 * 1024 * 1024, pdf: false)
    }
    do {
      try await queue.publish(.init(id: ordinaryID, projectID: projectID, items: ["a.bin", "b.bin", "c.bin"].map {
        .init(kind: .file, title: $0, value: $0)
      }))
      preconditionFailure("Ordinary aggregate limit bypassed")
    } catch {}
    do { _ = try ShareInboxQueue.stageFile(input, in: ordinaryDraft); preconditionFailure("Over-budget draft extended") } catch {}
    try await queue.remove(ordinaryID, draft: true)

    let fullID = UUID(), fullDraft = try await queue.draft(fullID)
    try sparseFile(root.appendingPathComponent("occupied"), bytes: ShareInboxQueue.maximumQueueBytes, pdf: false)
    do { _ = try ShareInboxQueue.stageFile(input, in: fullDraft); preconditionFailure("Queue budget bypassed during staging") } catch {}
    do {
      try await queue.publish(.init(id: fullID, projectID: projectID, items: [.init(kind: .text, title: "Text", value: "Text")]))
      preconditionFailure("Queue budget ignored manifest size")
    } catch {}
  }

  static func requireProtection(_ url: URL, _ label: String) {
    let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey])
    precondition(values?.isExcludedFromBackup == true, "\(label) must be excluded from backup")
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    let protection = attributes?[.protectionKey]
    precondition(protection as? String == FileProtectionType.complete.rawValue
      || protection as? FileProtectionType == .complete,
      "\(label) must have complete protection: \(String(describing: protection))")
  }

  static func requireRootProtection(_ url: URL, _ label: String) {
    let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey])
    precondition(values?.isExcludedFromBackup == true, "\(label) must be excluded from backup")
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    let protection = attributes?[.protectionKey]
    precondition(protection as? String == FileProtectionType.complete.rawValue
      || protection as? FileProtectionType == .complete
      || protection as? String == FileProtectionType.completeUnlessOpen.rawValue
      || protection as? FileProtectionType == .completeUnlessOpen,
      "\(label) must stay protected: \(String(describing: protection))")
  }

  static func requireWritingProtection(_ url: URL, _ label: String) {
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    let protection = attributes?[.protectionKey]
    precondition(protection as? String == FileProtectionType.completeUnlessOpen.rawValue
      || protection as? FileProtectionType == .completeUnlessOpen,
      "\(label) must use completeUnlessOpen while writing: \(String(describing: protection))")
  }

  static func sparseFile(_ url: URL, bytes: Int, pdf: Bool) throws {
    guard FileManager.default.createFile(atPath: url.path, contents: nil) else { preconditionFailure("Fixture creation failed") }
    let file = try FileHandle(forWritingTo: url)
    defer { try? file.close() }
    if pdf { try file.write(contentsOf: Data("%PDF-1.7\n".utf8)) }
    try file.truncate(atOffset: UInt64(bytes))
  }
  static func checkProtectionFailureAndConcurrency(project: ShareInboxProject) async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("share-resilience-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let queue = ShareInboxQueue(root: root)
    try await queue.updateProjects([project])
    let otherDraft = root.appendingPathComponent(".partial-other-draft", isDirectory: true)
    try FileManager.default.createDirectory(at: otherDraft, withIntermediateDirectories: true)
    let sentinel = otherDraft.appendingPathComponent("keep.txt")
    try Data("keep".utf8).write(to: sentinel)

    // A failure after publication must keep the shared request visible and
    // leave a retry marker instead of deleting it.
    let failedID = UUID()
    _ = try await queue.draft(failedID)
    let failedRequest = ShareInboxRequest(id: failedID, projectID: project.id,
      items: [ShareInboxItem(kind: .text, title: "保護失敗", value: "残す本文")])
    ShareInboxProtection.failFinishWritingForTesting = true
    try await queue.publish(failedRequest)
    precondition(!ShareInboxProtection.failFinishWritingForTesting)
    let published = root.appendingPathComponent(failedID.uuidString, isDirectory: true)
    precondition(FileManager.default.fileExists(atPath: published.appendingPathComponent("manifest.json").path))
    precondition(ShareInboxProtection.hasPendingRetry(root))
    let afterFailure = try await ShareInboxQueue(root: root).requests()
    precondition(afterFailure.contains(failedRequest), "published content lost after protection failure")
    precondition(FileManager.default.fileExists(atPath: sentinel.path), "other partial draft was touched")

    // The next launch pass protects the retained folder and clears the marker.
    precondition(ShareInboxProtection.applyExisting(root))
    ShareInboxProtection.clearPendingRetry(root)
    requireProtection(published, "published folder after retry")
    requireProtection(published.appendingPathComponent("manifest.json"), "published manifest after retry")

    // updateProjects also retains the file and marks retry on finish failure.
    ShareInboxProtection.failFinishWritingForTesting = true
    try await queue.updateProjects([project])
    precondition(!ShareInboxProtection.failFinishWritingForTesting)
    precondition(ShareInboxProtection.hasPendingRetry(root))
    let projectsAfterFailure = try await queue.projects()
    precondition(projectsAfterFailure == [project])
    precondition(FileManager.default.fileExists(atPath: sentinel.path), "other partial draft was touched")
    ShareInboxProtection.clearPendingRetry(root)

    // Two shares published concurrently both survive.
    let first = ShareInboxRequest(id: UUID(), projectID: project.id,
      items: [ShareInboxItem(kind: .text, title: "同時1", value: "一つ目")])
    let second = ShareInboxRequest(id: UUID(), projectID: project.id,
      items: [ShareInboxItem(kind: .text, title: "同時2", value: "二つ目")])
    _ = try await queue.draft(first.id)
    _ = try await queue.draft(second.id)
    async let publishFirst: Void = queue.publish(first)
    async let publishSecond: Void = queue.publish(second)
    _ = try await (publishFirst, publishSecond)
    let concurrent = try await ShareInboxQueue(root: root).requests()
    precondition(concurrent.contains(first) && concurrent.contains(second), "concurrent shares did not both survive")

    // A folder that vanishes between listing and reading is skipped instead of
    // failing the whole inspection.
    let deleteRoot = FileManager.default.temporaryDirectory.appendingPathComponent("share-vanish-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: deleteRoot) }
    let vanishQueue = ShareInboxQueue(root: deleteRoot)
    try await vanishQueue.updateProjects([project])
    let keep = ShareInboxRequest(id: UUID(), projectID: project.id,
      items: [ShareInboxItem(kind: .text, title: "残る", value: "残す")])
    let vanish = ShareInboxRequest(id: UUID(), projectID: project.id,
      items: [ShareInboxItem(kind: .text, title: "消える", value: "消す")])
    _ = try await vanishQueue.draft(keep.id)
    _ = try await vanishQueue.draft(vanish.id)
    try await vanishQueue.publish(keep)
    try await vanishQueue.publish(vanish)
    let vanishURL = deleteRoot.appendingPathComponent(vanish.id.uuidString, isDirectory: true)
    ShareInboxQueue.inspectHook = {
      try? FileManager.default.removeItem(at: vanishURL)
      ShareInboxQueue.inspectHook = nil
    }
    defer { ShareInboxQueue.inspectHook = nil }
    let inspected = try await vanishQueue.inspect()
    precondition(inspected.requests == [keep] && inspected.invalidIDs.isEmpty,
                 "vanished folder during inspection failed the queue: requests=\(inspected.requests.map(\.id)) invalid=\(inspected.invalidIDs) expected=\(keep.id)")

    // A manifest that remains but points at a missing staged file is broken,
    // not silently skipped, so the UI can show it as unreadable.
    let missingRoot = FileManager.default.temporaryDirectory.appendingPathComponent("share-missing-file-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: missingRoot) }
    let missingQueue = ShareInboxQueue(root: missingRoot)
    try await missingQueue.updateProjects([project])
    let missingID = UUID(), missingDraft = try await missingQueue.draft(missingID)
    let original = missingRoot.appendingPathComponent("original.txt")
    try Data("共有ファイル".utf8).write(to: original)
    let stagedName = try ShareInboxQueue.stageFile(original, in: missingDraft)
    let missingRequest = ShareInboxRequest(id: missingID, projectID: project.id,
      items: [ShareInboxItem(kind: .file, title: "原本.txt", value: stagedName)])
    try await missingQueue.publish(missingRequest)
    let publishedFile = missingRoot.appendingPathComponent(missingID.uuidString).appendingPathComponent(stagedName)
    try FileManager.default.removeItem(at: publishedFile)
    let missingInspection = try await missingQueue.inspect()
    precondition(missingInspection.requests.isEmpty && missingInspection.invalidIDs == [missingID],
                 "missing inner file must be reported as unreadable, not skipped")
  }

}
