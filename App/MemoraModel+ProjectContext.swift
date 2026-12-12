import Foundation

extension MemoraModel {
  func invalidateProjectEvidence(_ targets: [ProjectCitation.Target]) {
    Task { try? await ProjectSearchIndex.shared.remove(targets: targets) }
  }

  func projectEvidenceAllowed(_ target: ProjectCitation.Target, projectID: UUID, cloud: Bool) -> Bool {
    guard currentTeamID == nil, !isRestoring, !isStoreProtected, space(id: projectID) != nil else { return false }
    let scope = aiEvidenceFolderIDs(for: projectID)
    switch target {
    case .source(let id):
      guard let value = source(id: id),
            value.folderIDs.contains(where: scope.contains),
            value.canProvideText else { return false }
      return !cloud || RecordAccessPolicy.allows(value.privacy, purpose: .cloudAI)
    case .meeting(let id):
      guard let value = meeting(id: id),
            value.folderIDs.contains(where: scope.contains) else { return false }
      return !cloud || allowsRecordAccess(id, purpose: .cloudAI)
    case .document(let id):
      // Existing documents have no external-send permission. They remain local
      // evidence until a document-specific permission is explicitly provided.
      return !cloud && document(id: id)?.folderIDs.contains(where: scope.contains) == true
    case .task(let id):
      guard let task = self.task(id: id),
            let recordID = task.meetingID,
            meeting(id: recordID)?.folderIDs.contains(where: scope.contains) == true else { return false }
      return !cloud || allowsTaskAccess(task, purpose: .cloudAI)
    }
  }

  func projectEvidenceStillAvailable(_ citations: [ProjectCitation], projectID: UUID, cloud: Bool) async -> Bool {
    let workspaceID = currentTeamID
    guard citations.count <= 128 else { return false }
    for citation in citations {
      guard !Task.isCancelled, currentTeamID == workspaceID,
            projectCitationAllowed(citation, projectID: projectID, cloud: cloud) else { return false }
      let text: String
      switch citation.target {
      case .source(let id):
        guard let name = source(id: id)?.extractedTextReference,
              let blocks = try? await ProjectSourceTextReader.readAsync(name),
              source(id: id)?.extractedTextReference == name else { return false }
        text = blocks.filter { citation.page == nil || $0.page == citation.page }.map(\.text).joined(separator: "\n")
      case .meeting(let id):
        guard let record = meeting(id: id) else { return false }
        if citation.photo != nil {
          guard let entry = currentPhotoEvidence(citation) else { return false }
          text = entry.text
        } else {
          // The stored lists are originals too: knowledge evidence may quote a
          // decision or an open question that is not repeated in the summary.
          text = ([record.summary, record.summaryKnowledgeText]
            + record.decisions + record.openQuestions + record.keyPoints
            + record.transcript.map(\.text)).joined(separator: "\n")
        }
      case .document(let id): text = document(id: id)?.plainText ?? ""
      case .task(let id):
        guard let task = self.task(id: id) else { return false }
        text = [task.title, task.detail, task.assignee].compactMap { $0 }.joined(separator: "\n")
      }
      guard !Task.isCancelled, currentTeamID == workspaceID, !citation.excerpt.isEmpty, text.contains(citation.excerpt),
            projectCitationAllowed(citation, projectID: projectID, cloud: cloud) else { return false }
    }
    return !Task.isCancelled && currentTeamID == workspaceID && !isRestoring && !isStoreProtected
  }

  func projectCitationAllowed(_ citation: ProjectCitation, projectID: UUID, cloud: Bool) -> Bool {
    guard projectEvidenceAllowed(citation.target, projectID: projectID, cloud: cloud) else { return false }
    if citation.photo != nil {
      return !cloud && currentPhotoEvidence(citation) != nil
    }
    if case .meeting(let id) = citation.target, let recordedAt = citation.recordedAt {
      return meeting(id: id)?.createdAt == recordedAt
    }
    return true
  }

  func projectContext(question: String, projectID: UUID, cloud: Bool, budget: Int,
                      onlyTarget: ProjectCitation.Target? = nil,
                      selectedTargets: Set<ProjectCitation.Target>? = nil) async -> ProjectContextBuilder.Context {
    let workspaceID = currentTeamID
    let generation = aiWorkspaceGeneration
    let empty = ProjectContextBuilder.build(question: question, projectID: projectID, chunks: [], allowed: [], characterBudget: 0)
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, space(id: projectID) != nil else { return empty }
    var inputs: [ProjectEvidenceInput] = []
    var allowed: Set<ProjectCitation.Target> = []
    // A folder's chat reads its own files and everything below it, which is how
    // a parent folder can answer across its regular meetings.
    let scope = aiEvidenceFolderIDs(for: projectID)
    let records = meetings.filter { $0.folderIDs.contains(where: scope.contains) }
    for record in records where (onlyTarget == nil || onlyTarget == .meeting(record.id))
      && (selectedTargets?.contains(.meeting(record.id)) ?? true)
      && projectEvidenceAllowed(.meeting(record.id), projectID: projectID, cloud: cloud) {
      let target = ProjectCitation.Target.meeting(record.id)
      allowed.insert(target)
      var blocks = [ProjectSourceText(text: record.summary)]
      if !record.summaryKnowledgeText.isEmpty {
        blocks += record.summaryKnowledgeText.components(separatedBy: "\n").filter { !record.summary.contains($0) }.map { ProjectSourceText(text: $0) }
      }
      blocks += record.transcript.map { ProjectSourceText(text: $0.text, time: $0.timestamp) }
      inputs.append(ProjectEvidenceInput(target: target, title: record.displayTitle, blocks: blocks, recordedAt: record.createdAt))
    }
    let recordIDs = Set(records.map(\.id))
    for task in tasks where task.meetingID.map(recordIDs.contains) == true && !task.isCompleted {
      let target = ProjectCitation.Target.task(task.id)
      guard onlyTarget == nil || onlyTarget == target else { continue }
      guard selectedTargets?.contains(target) ?? true else { continue }
      guard projectEvidenceAllowed(target, projectID: projectID, cloud: cloud) else { continue }
      allowed.insert(target)
      let text = [task.title, task.detail, task.assignee].compactMap { $0 }.joined(separator: "\n")
      inputs.append(ProjectEvidenceInput(target: target, title: "タスク · \(task.title)", blocks: [ProjectSourceText(text: text)]))
    }
    if !cloud {
      for document in documents where document.folderIDs.contains(where: scope.contains) {
        let target = ProjectCitation.Target.document(document.id)
        guard onlyTarget == nil || onlyTarget == target else { continue }
        guard selectedTargets?.contains(target) ?? true else { continue }
        allowed.insert(target)
        inputs.append(ProjectEvidenceInput(target: target, title: document.displayTitle, blocks: [ProjectSourceText(text: document.plainText)]))
      }
    }
    let sources = projectSources.filter {
      $0.folderIDs.contains(where: scope.contains) && $0.canProvideText
    }
    for source in sources {
      let target = ProjectCitation.Target.source(source.id)
      guard onlyTarget == nil || onlyTarget == target else { continue }
      guard selectedTargets?.contains(target) ?? true else { continue }
      guard projectEvidenceAllowed(target, projectID: projectID, cloud: cloud), let name = source.extractedTextReference else { continue }
      guard let blocks = try? await ProjectSourceTextReader.readAsync(name),
            self.source(id: source.id)?.extractedTextReference == name else { continue }
      guard !Task.isCancelled, currentTeamID == workspaceID, aiWorkspaceGeneration == generation,
            !isRestoring, !isStoreProtected else { return empty }
      guard projectEvidenceAllowed(target, projectID: projectID, cloud: cloud) else { continue }
      allowed.insert(target)
      inputs.append(ProjectEvidenceInput(target: target, title: source.title, blocks: blocks))
    }
    // Record photos have a local OCR index. Keep this evidence out of the FTS
    // snapshot shared with cloud requests, and index a bounded pending batch.
    var photoEntries: [MediaIndexEntry] = []
    if !cloud {
      let names = Set(records.filter { allowed.contains(.meeting($0.id)) }.flatMap { $0.photoFileNames ?? [] })
      photoEntries = await photoEvidenceEntries(for: names)
      guard !Task.isCancelled, aiWorkspaceGeneration == generation, currentTeamID == workspaceID else { return empty }
    }
    let currentAllowed = allowed.filter { projectEvidenceAllowed($0, projectID: projectID, cloud: cloud) }
    let permittedInputs = inputs.filter { currentAllowed.contains($0.target) }
    let knowledgeSupport = projectKnowledgeSearchSupport(
      projectID: projectID, question: question,
      purpose: cloud ? .cloudAI : .onDeviceAI)
    let safeBudget = max(0, budget)
    let coverageNoticeFallback = "\n注記: 一部の資料は取得範囲が一部または未確認です。抜粋にない部分の内容は不明です。"
    // The fallback is short and complete, so reserve at most its length. That
    // avoids spending a full excerpt chunk on a source the query may not use.
    let hasUncertainSourceCoverage = permittedInputs.contains { input in
      guard case .source(let id) = input.target else { return false }
      return source(id: id)?.textCoverage != .complete
    }
    let coverageNoticeReserve = hasUncertainSourceCoverage ? coverageNoticeFallback.count : 0
    // A single-target read must not replace the full project's disposable index.
    let indexed: [ProjectEvidenceChunk]?
    if onlyTarget == nil, selectedTargets == nil {
      indexed = try? await ProjectSearchIndex.shared.retrieve(question: question, projectID: projectID, inputs: permittedInputs,
        expansions: knowledgeSupport.expansions)
    } else { indexed = nil }
    guard !Task.isCancelled, currentTeamID == workspaceID, aiWorkspaceGeneration == generation,
          !isRestoring, !isStoreProtected else { return empty }
    let photos = photoEntries
    let context = await Task.detached(priority: .userInitiated) {
      let chunks = indexed ?? permittedInputs.flatMap { input in
        input.blocks.flatMap { block in
          ProjectContextBuilder.split(block.text, projectID: projectID, target: input.target,
            title: input.title, page: block.page, time: block.time, recordedAt: input.recordedAt)
        }
      }
      let photoChunks = Self.photoEvidenceChunks(photos, namespace: projectID, allowed: Set(currentAllowed))
      return ProjectContextBuilder.build(question: question, projectID: projectID, chunks: chunks + photoChunks,
        allowed: Set(currentAllowed), characterBudget: max(0, safeBudget - coverageNoticeReserve), selectedTarget: onlyTarget,
        knowledgeBoosts: knowledgeSupport.boosts)
    }.value
    guard !Task.isCancelled, currentTeamID == workspaceID, aiWorkspaceGeneration == generation,
          !isRestoring, !isStoreProtected else { return empty }
    // The index read and the chunk build can suspend while the project loses a
    // reference or a permission. Re-check every citation against the current
    // project membership and, for sources, the exact evidence that was read.
    guard space(id: projectID) != nil, context.used.allSatisfy({ citation in
      guard projectEvidenceAllowed(citation.target, projectID: projectID, cloud: cloud) else { return false }
      guard case .source(let id) = citation.target else { return true }
      guard let snapshot = sources.first(where: { $0.id == id }), let current = source(id: id) else { return false }
      return current.hasSameReadableEvidence(as: snapshot)
    }) else { return empty }
    let uncertainSourceCitations: [(Int, ProjectSource.TextCoverage?)] = context.used.enumerated().compactMap { index, citation -> (Int, ProjectSource.TextCoverage?)? in
      guard case .source(let id) = citation.target,
            let current = source(id: id), current.textCoverage != .complete else { return nil }
      return (index + 1, current.textCoverage)
    }
    guard !uncertainSourceCitations.isEmpty else { return context }
    let numbers = uncertainSourceCitations.map { "【資料\($0.0)】" }.joined()
    let hasPartial = uncertainSourceCitations.contains { $0.1 == .partial }
    let hasUnknown = uncertainSourceCitations.contains { $0.1 == nil }
    let notice: String
    if hasPartial && hasUnknown {
      notice = "\n注記: \(numbers)は元資料の一部のみ、または取得範囲が未確認です。抜粋にない部分の内容は不明です。"
    } else if hasPartial {
      notice = "\n注記: \(numbers)は元資料の一部だけを取得できています。未取得部分の内容は不明です。"
    } else {
      notice = "\n注記: \(numbers)の取得範囲は未確認です。抜粋にない部分の内容は不明です。"
    }
    let remaining = safeBudget - context.text.count
    guard remaining > 0 else { return context }
    var updated = context
    if notice.count <= remaining {
      updated.text += notice
    } else if coverageNoticeFallback.count <= remaining {
      updated.text += coverageNoticeFallback
    } else {
      return context
    }
    return updated
  }
}
