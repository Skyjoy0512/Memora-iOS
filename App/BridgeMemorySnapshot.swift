import Foundation

enum BridgeSnapshotError: LocalizedError {
  case tooLarge
  case noRecords

  var errorDescription: String? {
    switch self {
    case .tooLarge: "共有する内容が大きすぎます。対象フォルダを絞るか、文字起こしの共有をオフにしてください。"
    case .noRecords: "共有できるデータがありません。対象フォルダと共有する項目を確認してください。"
    }
  }
}

/// Builds the small, explicitly selected part of Memora that the bridge may
/// mirror. Audio, photos, API keys, conversations and journal entries are never
/// included. Sensitive records are excluded even when a folder is selected.
@MainActor
enum BridgeMemorySnapshot {
  static func make(model: MemoraModel, settings: BridgeShareSettings) throws -> [String: Any] {
    let folders = Set(settings.folderIDs)
    #if DEBUG
    let includesSamples = ProcessInfo.processInfo.environment["MEMORA_BRIDGE_INCLUDE_SAMPLES"] == "1"
    #else
    let includesSamples = false
    #endif
    let meetings = model.meetings.filter { meeting in
      guard includesSamples || !SampleContent.isSample(meetingID: meeting.id) else { return false }
      guard meeting.privacy.classification != .sensitive else { return false }
      guard !folders.isEmpty else { return true }
      if let id = meeting.spaceID, folders.contains(id) { return true }
      return (meeting.additionalSpaceIDs ?? []).contains(where: folders.contains)
    }
    let meetingIDs = Set(meetings.map(\.id))
    let spaces = model.spaces.filter { folders.isEmpty || folders.contains($0.id) }
    let spaceNames = Dictionary(uniqueKeysWithValues: model.spaces.map { ($0.id, $0.name) })
    var items: [[String: Any]] = []

    for meeting in meetings {
      let projectID = meeting.spaceID?.uuidString
      let date = iso(meeting.createdAt)
      let base = [
        "date": date,
        "duration": Int(meeting.duration.rounded()),
        "source": meeting.source.rawValue,
        "project": meeting.spaceID.flatMap { spaceNames[$0] } ?? "",
        "privacy": meeting.privacy.classification.rawValue
      ] as [String: Any]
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

    if settings.includeTasks {
      for task in model.tasks {
        if let privacy = task.privacy, privacy.classification == .sensitive { continue }
        if let meetingID = task.meetingID {
          guard meetingIDs.contains(meetingID) else { continue }
        } else if !folders.isEmpty {
          continue
        }
        let payload: [String: Any] = [
          "completed": task.isCompleted,
          "assignee": task.assignee ?? "",
          "dueDate": task.dueDate.map(iso) ?? "",
          "progress": task.progress.rawValue,
          "recordID": task.meetingID?.uuidString ?? ""
        ]
        items.append(item(
          id: "task:\(task.id.uuidString)", kind: "task",
          projectID: task.meetingID.flatMap { model.meeting(id: $0)?.spaceID?.uuidString },
          recordID: task.meetingID?.uuidString,
          title: task.title, body: task.detail,
          revision: revision(task.completedAt ?? task.dueDate ?? .now), payload: payload
        ))
      }
    }

    if settings.includeDocuments {
      for document in model.documents where folders.isEmpty || document.spaceID.map(folders.contains) == true {
        items.append(item(
          id: "document:\(document.id.uuidString)", kind: "document",
          projectID: document.spaceID?.uuidString, recordID: nil,
          title: document.title, body: String(document.markdown.prefix(200_000)),
          revision: revision(document.updatedAt), payload: ["kind": document.kind.rawValue]
        ))
      }
    }

    if settings.includeKnowledge {
      let sources = Set(meetings.map(\.id))
      for knowledge in model.knowledgeItems {
        let sourceIDs = Set(knowledge.sourceIDs)
        guard !sourceIDs.isEmpty, sourceIDs.isSubset(of: sources) else { continue }
        let record = knowledge.sourceIDs.first { meetingIDs.contains($0) }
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
          "recordID": record?.uuidString ?? ""
        ]
        items.append(item(
          id: "knowledge:\(knowledge.id.uuidString)", kind: mirrorKind,
          projectID: record.flatMap { model.meeting(id: $0)?.spaceID?.uuidString },
          recordID: record?.uuidString,
          title: knowledge.subject, body: knowledge.currentValue,
          revision: knowledge.revision, updatedAt: knowledge.updatedAt, payload: payload
        ))
        for event in model.knowledgeEvents where event.knowledgeItemID == knowledge.id {
          let eventSources = Set(model.knowledgeEvidence
            .filter { event.evidenceIDs.contains($0.id) }
            .map(\.sourceID))
          guard !eventSources.isEmpty, eventSources.isSubset(of: sources) else { continue }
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
            projectID: record.flatMap { model.meeting(id: $0)?.spaceID?.uuidString },
            recordID: record?.uuidString,
            title: knowledge.subject, body: event.newValue ?? "",
            revision: Int(event.effectiveAt.timeIntervalSince1970),
            updatedAt: event.effectiveAt, payload: eventPayload
          ))
        }
        for evidenceID in knowledge.evidenceIDs {
          guard let evidence = model.knowledgeEvidence.first(where: { $0.id == evidenceID }),
                sources.contains(evidence.sourceID) else { continue }
          let evidencePayload: [String: Any] = [
            "sourceType": evidence.sourceType.rawValue,
            "sourceID": evidence.sourceID.uuidString,
            "audioStartTime": evidence.audioStartTime ?? -1,
            "audioEndTime": evidence.audioEndTime ?? -1,
            "page": evidence.page ?? 0,
            "recordID": record?.uuidString ?? ""
          ]
          items.append(item(
            id: "evidence:\(evidence.id.uuidString)", kind: "evidence",
            projectID: record.flatMap { model.meeting(id: $0)?.spaceID?.uuidString },
            recordID: record?.uuidString,
            title: knowledge.subject, body: evidence.excerpt,
            revision: knowledge.revision, updatedAt: knowledge.updatedAt, payload: evidencePayload
          ))
        }
      }
    }

    if settings.includePeople {
      let peopleIDs = Set(meetings.flatMap { $0.participantIDs ?? [] })
      for person in model.people where peopleIDs.contains(person.id) {
        items.append(item(
          id: "person:\(person.id.uuidString)", kind: "person",
          projectID: nil, recordID: nil,
          title: person.name, body: person.note ?? "",
          revision: revision(.now), payload: ["shared": true]
        ))
      }
    }

    guard !items.isEmpty else { throw BridgeSnapshotError.noRecords }
    for space in spaces {
      items.append(item(
        id: "project:\(space.id.uuidString)", kind: "project",
        projectID: space.id.uuidString, recordID: nil,
        title: space.name, body: "", revision: 1, payload: ["name": space.name]
      ))
    }

    let unique = Dictionary(items.map { ($0["itemID"] as! String, $0) }, uniquingKeysWith: { _, latest in latest })
    let selected = Array(unique.values)
    guard selected.count <= 5_000 else { throw BridgeSnapshotError.tooLarge }
    let body: [String: Any] = [
      "items": selected,
      "full": true,
      "syncedAt": ISO8601DateFormatter().string(from: .now),
      "expiresAt": ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(30 * 86_400)),
      "sharePolicy": ["enabled": settings.isEnabled, "revision": settings.policyRevision]
    ]
    guard (try? JSONSerialization.data(withJSONObject: body).count) ?? 0 <= 8_000_000 else {
      throw BridgeSnapshotError.tooLarge
    }
    return body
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
  private static func iso(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }
  private static func time(_ seconds: TimeInterval) -> String {
    let value = max(0, Int(seconds))
    return String(format: "%02d:%02d", value / 60, value % 60)
  }
}
