import Foundation

enum BridgeSnapshotError: LocalizedError {
  case tooLarge

  var errorDescription: String? {
    switch self {
    case .tooLarge: "共有する内容が大きすぎます。対象フォルダを絞るか、文字起こしの共有をオフにしてください。"
    }
  }
}

/// Builds the explicitly selected part of Memora that the bridge may mirror.
/// Audio, photos, API keys, conversations, journal entries and sensitive
/// records are never included. Knowledge is included only when every original
/// and every evidence row it depends on is also shareable.
@MainActor
enum BridgeMemorySnapshot {
  static func make(model: MemoraModel, settings: BridgeShareSettings) throws -> [String: Any] {
    let includeSamples = includesSamples
    let folders = expandedFolders(model: model,
      selected: settings.folderSelection == .selected ? settings.folderIDs : [])
    let allFolders = settings.folderSelection == .all
    func inFolders(_ ids: [UUID]) -> Bool {
      switch settings.folderSelection {
      case .none: return false
      case .all: return true
      case .selected: return ids.contains(where: folders.contains)
      }
    }

    let allMeetingsByID = Dictionary(model.meetings.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let allSourcesByID = Dictionary(model.projectSources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let allDocumentsByID = Dictionary(model.documents.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let allTasksByID = Dictionary(model.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let allPeopleByID = Dictionary(model.people.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    func allowed(_ privacy: RecordPrivacy) -> Bool {
      privacy.classification != .sensitive && RecordAccessPolicy.allows(privacy, purpose: .cloudAI)
    }
    func allowedMeeting(_ meeting: Meeting) -> Bool {
      allowed(meeting.effectivePrivacy)
    }
    func allowedSource(_ source: ProjectSource) -> Bool {
      allowed(source.privacy)
    }
    func allowedPerson(_ person: Person) -> Bool {
      allowed(person.effectivePrivacy)
    }
    func taskEffectivePrivacy(_ task: MemoraTask) -> RecordPrivacy? {
      let parentPrivacy = task.meetingID.flatMap { allMeetingsByID[$0]?.effectivePrivacy }
      if task.meetingID != nil {
        guard let parentPrivacy, allowed(parentPrivacy) else { return nil }
      }
      let effective: RecordPrivacy
      if let privacy = task.privacy {
        effective = RecordAccessPolicy.effectiveRelatedPrivacy(privacy, parent: parentPrivacy)
      } else if task.meetingID != nil, let parentPrivacy {
        effective = parentPrivacy
      } else {
        effective = RecordPrivacy()
      }
      guard allowed(effective) else { return nil }
      guard RecordAccessPolicy.allowsRelated(task.privacy, parentID: task.meetingID,
        parentPrivacy: parentPrivacy, purpose: .cloudAI, inheritsParent: true) else { return nil }
      return effective
    }
    func allowedTask(_ task: MemoraTask) -> Bool {
      taskEffectivePrivacy(task) != nil
    }
    func documentEffectivePrivacy(_ document: MemoraDocument) -> RecordPrivacy? {
      var sawOrigin = false
      var merged: RecordPrivacy?
      func include(_ privacy: RecordPrivacy) -> Bool {
        guard allowed(privacy) else { return false }
        sawOrigin = true
        guard var current = merged else {
          merged = privacy
          return true
        }
        if privacy.classification.rank > current.classification.rank {
          current.classification = privacy.classification
        }
        current.allowsCloudAI = current.allowsCloudAI && privacy.allowsCloudAI
        current.allowsAutomaticAgentAccess = current.allowsAutomaticAgentAccess && privacy.allowsAutomaticAgentAccess
        current.allowsAutomaticWebhook = current.allowsAutomaticWebhook && privacy.allowsAutomaticWebhook
        current.allowsTeamSharing = current.allowsTeamSharing && privacy.allowsTeamSharing
        current.blocksOneTimeCloudSummary = (current.blocksOneTimeCloudSummary == true || privacy.blocksOneTimeCloudSummary == true) ? true : nil
        if privacy.updatedAt > current.updatedAt { current.updatedAt = privacy.updatedAt }
        merged = current
        return true
      }
      func includeMeeting(_ id: UUID) -> Bool {
        guard let meeting = allMeetingsByID[id] else { return false }
        return include(meeting.effectivePrivacy)
      }
      func includeSource(_ id: UUID) -> Bool {
        guard let source = allSourcesByID[id] else { return false }
        return include(source.privacy)
      }
      func includeTask(_ id: UUID) -> Bool {
        guard let task = allTasksByID[id], let privacy = taskEffectivePrivacy(task) else { return false }
        return include(privacy)
      }
      func includePerson(_ id: UUID) -> Bool {
        guard let person = allPeopleByID[id] else { return false }
        return include(person.effectivePrivacy)
      }
      for id in document.sourceRecordIDs ?? [] where !includeMeeting(id) { return nil }
      for id in document.sourceProjectFileIDs ?? [] where !includeSource(id) { return nil }
      if let origin = document.draftOrigin {
        guard includeMeeting(origin.meetingID), includeTask(origin.taskID) else { return nil }
      }
      if let provenance = document.provenance {
        for reference in provenance.records {
          let ok: Bool
          switch reference.target {
          case .meeting(let id): ok = includeMeeting(id)
          case .task(let id): ok = includeTask(id)
          case .person(let id): ok = includePerson(id)
          case .journal: ok = false
          }
          guard ok else { return nil }
        }
        for source in provenance.projectSources where !includeSource(source.id) { return nil }
      }
      return sawOrigin ? merged : nil
    }
    func allowedDocument(_ document: MemoraDocument) -> Bool {
      documentEffectivePrivacy(document) != nil
    }

    let meetings = model.meetings.filter { meeting in
      guard includeSamples || !SampleContent.isSample(meetingID: meeting.id) else { return false }
      guard allowedMeeting(meeting) else { return false }
      return inFolders([meeting.spaceID].compactMap { $0 } + (meeting.additionalSpaceIDs ?? []))
    }
    let meetingIDs = Set(meetings.map(\.id))
    let meetingByID = Dictionary(uniqueKeysWithValues: meetings.map { ($0.id, $0) })
    let spaceNames = Dictionary(uniqueKeysWithValues: model.spaces.map { ($0.id, $0.name) })
    let meetingProject: (Meeting) -> UUID? = { $0.spaceID }
    let sources = model.projectSources.filter { source in
      guard allowedSource(source) else { return false }
      return inFolders([source.projectID].compactMap { $0 } + (source.additionalProjectIDs ?? []))
    }
    let sourceIDs = Set(sources.map(\.id))
    let sourceByID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
    let documents = model.documents.filter { document in
      if !includeSamples, let spaceID = document.spaceID, SampleContent.isSample(spaceID: spaceID) {
        return false
      }
      guard inFolders([document.spaceID].compactMap { $0 } + (document.additionalSpaceIDs ?? [])) else { return false }
      return allowedDocument(document)
    }
    let documentIDs = Set(documents.map(\.id))
    let documentByID = Dictionary(uniqueKeysWithValues: documents.map { ($0.id, $0) })
    let tasks: [MemoraTask]
    if settings.includeTasks {
      tasks = model.tasks.filter { task in
        if !includeSamples && SampleContent.isSample(task: task) { return false }
        guard allowedTask(task) else { return false }
        if let meetingID = task.meetingID {
          return meetingIDs.contains(meetingID)
        }
        return allFolders
      }
    } else {
      tasks = []
    }
    let taskIDs = Set(tasks.map(\.id))
    let taskByID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
    let people: [Person]
    if settings.includePeople {
      let participantIDs = Set(meetings.flatMap { $0.participantIDs ?? [] })
      people = model.people.filter { person in
        guard participantIDs.contains(person.id) else { return false }
        guard includeSamples || !SampleContent.isSample(personID: person.id) else { return false }
        return allowedPerson(person)
      }
    } else {
      people = []
    }
    let peopleByID = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0) })
    let personIDs = Set(people.map(\.id))

    func projectID(forSource sourceID: UUID) -> UUID? {
      if let meeting = meetingByID[sourceID] { return meetingProject(meeting) }
      if let source = sourceByID[sourceID] { return source.projectID }
      if let document = documentByID[sourceID] { return document.spaceID }
      if let task = taskByID[sourceID] { return task.meetingID.flatMap { meetingByID[$0] }.flatMap(meetingProject) }
      return nil
    }
    func recordID(forSource sourceID: UUID) -> String? {
      if meetingByID[sourceID] != nil || sourceByID[sourceID] != nil || documentByID[sourceID] != nil ||
          taskByID[sourceID] != nil || peopleByID[sourceID] != nil {
        return sourceID.uuidString
      }
      return nil
    }

    var items: [[String: Any]] = []

    for meeting in meetings {
      let projectID = meetingProject(meeting)?.uuidString
      let date = iso(meeting.createdAt)
      let base: [String: Any] = [
        "date": date,
        "duration": Int(meeting.duration.rounded()),
        "source": meeting.source.rawValue,
        "project": meeting.spaceID.flatMap { spaceNames[$0] } ?? "",
        "privacy": meeting.privacy.classification.rawValue
      ]
      items.append(item(
        id: "record:\(meeting.id.uuidString)", kind: "record",
        projectID: projectID, recordID: meeting.id.uuidString,
        title: meeting.displayTitle, body: "",
        revision: revision(meeting.createdAt), payload: base
      ))
      if settings.includeSummaries, !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        items.append(item(
          id: "summary:\(meeting.id.uuidString)", kind: "summary",
          projectID: projectID, recordID: meeting.id.uuidString,
          title: "\(meeting.displayTitle) の要約", body: String(meeting.summary.prefix(180_000)),
          revision: revision(meeting.createdAt), payload: base
        ))
      }
      if settings.includeNotes, !meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        items.append(item(
          id: "note:\(meeting.id.uuidString)", kind: "note",
          projectID: projectID, recordID: meeting.id.uuidString,
          title: "\(meeting.displayTitle) のノート", body: String(meeting.notes.prefix(200_000)),
          revision: revision(meeting.createdAt), payload: base
        ))
      }
      if settings.includeTranscripts, !meeting.transcript.isEmpty {
        let transcript = meeting.transcript.prefix(4_000).map { segment in
          "[\(time(segment.timestamp))] \(segment.speaker): \(segment.text)"
        }.joined(separator: "\n")
        items.append(item(
          id: "transcript:\(meeting.id.uuidString)", kind: "transcript",
          projectID: projectID, recordID: meeting.id.uuidString,
          title: "\(meeting.displayTitle) の文字起こし", body: String(transcript.prefix(200_000)),
          revision: revision(meeting.createdAt), payload: base
        ))
      }
    }

    for task in tasks {
      let parentMeeting = task.meetingID.flatMap { meetingByID[$0] }
      let payload: [String: Any] = [
        "completed": task.isCompleted,
        "assignee": task.assignee ?? "",
        "dueDate": task.dueDate.map(iso) ?? "",
        "progress": task.progress.rawValue,
        "recordID": task.meetingID?.uuidString ?? ""
      ]
      items.append(item(
        id: "task:\(task.id.uuidString)", kind: "task",
        projectID: parentMeeting?.spaceID?.uuidString,
        recordID: task.meetingID?.uuidString,
        title: task.title, body: String(task.detail.prefix(200_000)),
        revision: revision(task.completedAt ?? task.dueDate ?? task.workDate ?? .distantPast),
        payload: payload
      ))
    }

    if settings.includeDocuments {
      for document in documents {
        items.append(item(
          id: "document:\(document.id.uuidString)", kind: "document",
          projectID: document.spaceID?.uuidString, recordID: nil,
          title: document.title, body: String(document.plainText.prefix(200_000)),
          revision: revision(document.updatedAt), payload: ["kind": document.kind.rawValue]
        ))
      }
      for source in sources where source.kind != .note {
        let text = sourceText(source)
        let payload: [String: Any] = [
          "sourceKind": source.kind.rawValue,
          "url": sanitizedURL(source.originalURL),
          "pageCount": source.pageCount ?? 0,
          "coverage": source.textCoverage?.rawValue ?? "",
          "status": source.processingStatus.rawValue
        ]
        items.append(item(
          id: "source:\(source.id.uuidString)", kind: "source",
          projectID: source.projectID?.uuidString, recordID: nil,
          title: source.title, body: text,
          revision: revision(source.updatedAt), payload: payload
        ))
      }
    }

    if settings.includeNotes {
      for source in sources where source.kind == .note {
        let payload: [String: Any] = [
          "sourceKind": source.kind.rawValue,
          "recordID": source.id.uuidString
        ]
        items.append(item(
          id: "note:\(source.id.uuidString)", kind: "note",
          projectID: source.projectID?.uuidString, recordID: source.id.uuidString,
          title: source.title, body: sourceText(source),
          revision: revision(source.updatedAt), payload: payload
        ))
      }
    }

    if settings.includeKnowledge {
      let evidenceByID = Dictionary(uniqueKeysWithValues: model.knowledgeEvidence.map { ($0.id, $0) })
      var eventsByKnowledge: [UUID: [KnowledgeEvent]] = [:]
      for event in model.knowledgeEvents {
        eventsByKnowledge[event.knowledgeItemID, default: []].append(event)
      }
      let allowedSourceIDs = meetingIDs.union(sourceIDs).union(documentIDs).union(taskIDs).union(personIDs)

      // The existing access policy is reused over the resolved originals. A
      // source category whose toggle is off cannot become a back door through
      // Knowledge evidence.
      func privacy(for evidence: KnowledgeEvidence) -> RecordPrivacy? {
        switch evidence.sourceType {
        case .meeting:
          guard settings.includeTranscripts, meetingIDs.contains(evidence.sourceID),
                let meeting = allMeetingsByID[evidence.sourceID] else { return nil }
          let value = meeting.effectivePrivacy
          return allowed(value) ? value : nil
        case .source:
          guard let source = allSourcesByID[evidence.sourceID] else { return nil }
          if source.kind == .note {
            guard settings.includeNotes, sourceIDs.contains(evidence.sourceID) else { return nil }
          } else {
            guard settings.includeDocuments, sourceIDs.contains(evidence.sourceID) else { return nil }
          }
          return allowed(source.privacy) ? source.privacy : nil
        case .document:
          guard settings.includeDocuments, documentIDs.contains(evidence.sourceID),
                let document = allDocumentsByID[evidence.sourceID] else { return nil }
          return documentEffectivePrivacy(document)
        case .task:
          guard settings.includeTasks, taskIDs.contains(evidence.sourceID),
                let task = allTasksByID[evidence.sourceID] else { return nil }
          return taskEffectivePrivacy(task)
        case .person:
          guard settings.includePeople, personIDs.contains(evidence.sourceID),
                let person = allPeopleByID[evidence.sourceID] else { return nil }
          let value = person.effectivePrivacy
          return allowed(value) ? value : nil
        }
      }

      for knowledge in model.knowledgeItems {
        guard !knowledge.sourceIDs.isEmpty,
              knowledge.sourceIDs.allSatisfy(allowedSourceIDs.contains) else { continue }
        let resolvedEvidence = knowledge.evidenceIDs.map { evidenceByID[$0] }
        guard KnowledgeAccessPolicy.allows(
          knowledge, resolvedEvidence: resolvedEvidence,
          purpose: .cloudAI, privacy: { privacy(for: $0) }
        ) else { continue }
        let resolvedSources = knowledge.sourceIDs
        let primaryRecordID = resolvedSources.compactMap { recordID(forSource: $0) }.first
        let primaryProjectID = resolvedSources.compactMap { projectID(forSource: $0) }.first?.uuidString
        let mirrorKind: String = switch knowledge.kind {
        case .decision: "decision"
        case .openQuestion: "open_question"
        default: "knowledge"
        }
        let payload: [String: Any] = [
          "kind": knowledge.kind.rawValue,
          "status": knowledge.status.rawValue,
          "reviewState": knowledge.reviewState.rawValue,
          "sourceIDs": knowledge.sourceIDs.map(\.uuidString),
          "recordID": primaryRecordID ?? ""
        ]
        items.append(item(
          id: "knowledge:\(knowledge.id.uuidString)", kind: mirrorKind,
          projectID: primaryProjectID,
          recordID: primaryRecordID,
          title: knowledge.subject, body: knowledge.currentValue,
          revision: knowledge.revision, updatedAt: knowledge.updatedAt, payload: payload
        ))
        for event in eventsByKnowledge[knowledge.id] ?? [] {
          guard !event.evidenceIDs.isEmpty else { continue }
          let eventEvidence = event.evidenceIDs.map { evidenceByID[$0] }
          guard eventEvidence.allSatisfy({ evidence in
            guard let evidence else { return false }
            return privacy(for: evidence) != nil
          }) else { continue }
          let eventSources = Set(eventEvidence.compactMap { $0 }.map(\.sourceID))
          let eventPayload: [String: Any] = [
            "eventType": event.eventType.rawValue,
            "previousValue": event.previousValue ?? "",
            "newValue": event.newValue ?? "",
            "reason": event.reason ?? "",
            "effectiveAt": iso(event.effectiveAt),
            "knowledgeKind": knowledge.kind.rawValue,
            "sourceIDs": eventSources.map(\.uuidString)
          ]
          items.append(item(
            id: "knowledge_event:\(event.id.uuidString)", kind: "knowledge_event",
            projectID: primaryProjectID,
            recordID: primaryRecordID,
            title: knowledge.subject, body: event.newValue ?? "",
            revision: Int(event.effectiveAt.timeIntervalSince1970),
            updatedAt: event.effectiveAt, payload: eventPayload
          ))
        }
        for evidenceID in knowledge.evidenceIDs {
          guard let evidence = evidenceByID[evidenceID], privacy(for: evidence) != nil else { continue }
          let evidencePayload: [String: Any] = [
            "sourceType": evidence.sourceType.rawValue,
            "sourceID": evidence.sourceID.uuidString,
            "audioStartTime": evidence.audioStartTime ?? -1,
            "audioEndTime": evidence.audioEndTime ?? -1,
            "page": evidence.page ?? 0,
            "recordID": primaryRecordID ?? ""
          ]
          items.append(item(
            id: "evidence:\(evidence.id.uuidString)", kind: "evidence",
            projectID: primaryProjectID,
            recordID: primaryRecordID,
            title: knowledge.subject, body: String(evidence.excerpt.prefix(4_000)),
            revision: knowledge.revision, updatedAt: knowledge.updatedAt, payload: evidencePayload
          ))
        }
      }
    }

    for person in people {
      let payload: [String: Any] = ["shared": true]
      items.append(item(
        id: "person:\(person.id.uuidString)", kind: "person",
        projectID: nil, recordID: nil,
        title: person.name, body: String((person.note ?? "").prefix(200_000)),
        revision: stableRevision("person:\(person.name):\(person.note ?? "")"), payload: payload
      ))
    }

    var unique = Dictionary(items.map { ($0["itemID"] as! String, $0) }, uniquingKeysWith: { _, latest in latest })
    let usedProjectIDs = Set(unique.values.compactMap { $0["projectID"] as? String })
    for space in model.spaces {
      guard usedProjectIDs.contains(space.id.uuidString) else { continue }
      if !includeSamples && SampleContent.isSample(spaceID: space.id) { continue }
      let projectItem = item(
        id: "project:\(space.id.uuidString)", kind: "project",
        projectID: space.id.uuidString, recordID: nil,
        title: space.name, body: "", revision: 1, payload: ["name": space.name]
      )
      unique[projectItem["itemID"] as! String] = projectItem
    }

    let selected = unique.values.sorted { ($0["itemID"] as! String) < ($1["itemID"] as! String) }
    guard selected.count <= 5_000 else { throw BridgeSnapshotError.tooLarge }
    return [
      "items": selected,
      "full": true,
      "syncedAt": ISO8601DateFormatter().string(from: .now),
      "expiresAt": ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(30 * 86_400)),
      "sharePolicy": ["enabled": settings.isEnabled, "revision": settings.policyRevision]
    ]
  }

  private static var includesSamples: Bool {
    #if DEBUG
    ProcessInfo.processInfo.environment["MEMORA_BRIDGE_INCLUDE_SAMPLES"] == "1"
    #else
    false
    #endif
  }

  private static func expandedFolders(model: MemoraModel, selected: [UUID]) -> Set<UUID> {
    let chosen = Set(selected)
    guard !chosen.isEmpty else { return [] }
    var expanded = chosen
    var changed = true
    while changed {
      changed = false
      for space in model.spaces where !expanded.contains(space.id) {
        if let parent = space.parentFolderID, expanded.contains(parent) {
          expanded.insert(space.id)
          changed = true
        }
      }
    }
    return expanded
  }

  private static func sourceText(_ source: ProjectSource) -> String {
    if let reference = source.extractedTextReference,
       let blocks = try? ProjectSourceTextReader.read(reference) {
      let joined = blocks.map { block -> String in
        var prefix = ""
        if let page = block.page { prefix += "[p.\(page)] " }
        if let time = block.time { prefix += "[\(Self.time(time))] " }
        return prefix + block.text
      }.joined(separator: "\n")
      if !joined.isEmpty { return String(joined.prefix(200_000)) }
    }
    return String((source.summary ?? "").prefix(200_000))
  }

  private static func sanitizedURL(_ url: URL?) -> String {
    guard let url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return "" }
    components.query = nil
    components.fragment = nil
    components.user = nil
    components.password = nil
    return components.string ?? ""
  }

  private static func item(id: String, kind: String, projectID: String?, recordID: String?,
                           title: String, body: String, revision: Int,
                           updatedAt: Date = .now, payload: [String: Any]) -> [String: Any] {
    var value: [String: Any] = [
      "itemID": id,
      "kind": kind,
      "title": String(title.prefix(500)),
      "body": String(body.prefix(200_000)),
      "revision": revision,
      "updatedAt": iso(updatedAt),
      "payload": payload
    ]
    if let projectID { value["projectID"] = projectID }
    if let recordID { value["recordID"] = recordID }
    return value
  }

  private static func revision(_ date: Date) -> Int { Int(date.timeIntervalSince1970) }

  private static func stableRevision(_ text: String) -> Int {
    var hash: UInt32 = 2_166_136_261
    for byte in text.utf8 {
      hash ^= UInt32(byte)
      hash = hash &* 16_777_619
    }
    return Int(hash & 0x7fff_ffff)
  }

  private static func iso(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }
  private static func time(_ seconds: TimeInterval) -> String {
    let value = max(0, Int(seconds))
    return String(format: "%02d:%02d", value / 60, value % 60)
  }
}
