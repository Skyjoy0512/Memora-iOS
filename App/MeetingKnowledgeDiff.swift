import Foundation

/// The difference between what the previous meeting left and what this one
/// holds. Only changes that really exist appear: a section with nothing in it
/// is not drawn, and a value that was simply repeated is not a change.
struct MeetingKnowledgeDiff: Equatable, Sendable {
  struct Change: Identifiable, Equatable, Sendable {
    enum Kind: String, Sendable {
      case newDecision
      case changedDecision
      case resolvedQuestion
      case reopenedQuestion
      case newOpenQuestion
      case newRisk
      case carriedQuestion
      case newTask
    }

    var id: String
    var kind: Kind
    var subject: String
    var value: String
    var previousValue: String?
    var reason: String?
    var date: Date
    var sourceID: UUID?
    var audioStartTime: TimeInterval?
  }

  var changes: [Change] = []
  var isEmpty: Bool { changes.isEmpty }

  func changes(of kinds: Set<Change.Kind>) -> [Change] {
    changes.filter { kinds.contains($0.kind) }
  }
}

/// A task reduced to what the diff shows, so the comparison can be exercised
/// without the task store.
struct MeetingKnowledgeTask: Equatable, Sendable {
  var id: UUID
  var title: String
  var assignee: String?
  var due: Date?
}

enum MeetingKnowledgeDiffBuilder {
  static let maximumChanges = 40
  static let maximumCarried = 6

  /// `currentSourceIDs` is the record the person is reading; `previousSourceIDs`
  /// is the one immediately before it in the same series or folder. A subject
  /// present in both is not new even when the newer record repeated it.
  static func diff(currentSourceIDs: Set<UUID>, previousSourceIDs: Set<UUID>,
                   items: [KnowledgeItem], events: [KnowledgeEvent],
                   evidence: [KnowledgeEvidence]) -> MeetingKnowledgeDiff {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for row in evidence { evidenceByID[row.id] = row }

    func cites(_ item: KnowledgeItem, _ sourceIDs: Set<UUID>) -> Bool {
      item.evidenceIDs.contains { id in
        guard let row = evidenceByID[id] else { return false }
        return sourceIDs.contains(row.sourceID)
      }
    }

    func key(_ item: KnowledgeItem) -> String {
      if let subjectKey = item.subjectKey, !subjectKey.isEmpty {
        return item.kind.rawValue + "\u{1F}" + subjectKey
      }
      return item.kind.rawValue + "\u{1F}" + KnowledgeSubjectKey.normalized(item.subject)
    }

    let currentItems = items.filter { cites($0, currentSourceIDs) }
    let previousItems = items.filter { cites($0, previousSourceIDs) && !cites($0, currentSourceIDs) }
    let previousKeys = Set(previousItems.map(key))
    var changes: [MeetingKnowledgeDiff.Change] = []
    var seen: Set<String> = []

    func append(_ change: MeetingKnowledgeDiff.Change) {
      guard changes.count < maximumChanges, seen.insert(change.id).inserted else { return }
      changes.append(change)
    }

    func firstSource(_ item: KnowledgeItem) -> (UUID, TimeInterval?)? {
      for id in item.evidenceIDs {
        guard let row = evidenceByID[id], currentSourceIDs.contains(row.sourceID) else { continue }
        return (row.sourceID, row.audioStartTime)
      }
      guard let row = item.evidenceIDs.compactMap({ evidenceByID[$0] }).first else { return nil }
      return (row.sourceID, row.audioStartTime)
    }

    let contradicted = Dictionary(grouping: events.filter { $0.eventType == .contradicted },
                                  by: \.knowledgeItemID)
    for item in currentItems where item.isCurrent {
      let source = firstSource(item)
      switch item.kind {
      case .decision, .commitment:
        if item.status == .proposed {
          let history = contradicted[item.id]?.max { $0.effectiveAt < $1.effectiveAt }
          append(.init(
            id: "changed:" + item.id.uuidString,
            kind: .changedDecision,
            subject: item.subject,
            value: item.currentValue,
            previousValue: history?.previousValue,
            reason: history?.reason,
            date: item.effectiveAt,
            sourceID: source?.0,
            audioStartTime: source?.1))
        } else if !previousKeys.contains(key(item)) {
          append(.init(
            id: "decision:" + item.id.uuidString, kind: .newDecision,
            subject: item.subject, value: item.currentValue, previousValue: nil,
            reason: nil, date: item.effectiveAt,
            sourceID: source?.0, audioStartTime: source?.1))
        }
      case .openQuestion, .issue:
        if item.status == .unresolved, !previousKeys.contains(key(item)) {
          append(.init(
            id: "question:" + item.id.uuidString, kind: .newOpenQuestion,
            subject: item.subject, value: item.currentValue, previousValue: nil,
            reason: nil, date: item.effectiveAt,
            sourceID: source?.0, audioStartTime: source?.1))
        }
      case .risk:
        if item.status != .resolved, !previousKeys.contains(key(item)) {
          append(.init(
            id: "risk:" + item.id.uuidString, kind: .newRisk,
            subject: item.subject, value: item.currentValue, previousValue: nil,
            reason: nil, date: item.effectiveAt,
            sourceID: source?.0, audioStartTime: source?.1))
        }
      default:
        break
      }
    }

    // A resolution updates the question in place, so the event, not the item,
    // says that this meeting answered it.
    let currentEvidenceIDs = Set(evidence.filter { currentSourceIDs.contains($0.sourceID) }.map(\.id))
    for event in events.sorted(by: { $0.effectiveAt > $1.effectiveAt }) {
      guard !event.evidenceIDs.isEmpty,
            !Set(event.evidenceIDs).isDisjoint(with: currentEvidenceIDs),
            let item = items.first(where: { $0.id == event.knowledgeItemID }) else { continue }
      switch event.eventType {
      case .resolved:
        append(.init(
          id: "resolved:" + event.id.uuidString, kind: .resolvedQuestion,
          subject: item.subject, value: event.newValue ?? item.currentValue,
          previousValue: event.previousValue, reason: event.reason,
          date: event.effectiveAt, sourceID: nil, audioStartTime: nil))
      case .reopened:
        append(.init(
          id: "reopened:" + event.id.uuidString, kind: .reopenedQuestion,
          subject: item.subject, value: event.newValue ?? item.currentValue,
          previousValue: event.previousValue, reason: event.reason,
          date: event.effectiveAt, sourceID: nil, audioStartTime: nil))
      default:
        break
      }
    }

    // A question the previous meeting left open and this one did not answer.
    let resolvedIDs = Set(events.filter { $0.eventType == .resolved }.map(\.knowledgeItemID))
    let carried = previousItems
      .filter { ($0.kind == .openQuestion || $0.kind == .issue)
        && $0.status == .unresolved && !resolvedIDs.contains($0.id) }
      .prefix(maximumCarried)
    for item in carried {
      append(.init(
        id: "carried:" + item.id.uuidString, kind: .carriedQuestion,
        subject: item.subject, value: item.currentValue, previousValue: nil,
        reason: nil, date: item.effectiveAt, sourceID: nil, audioStartTime: nil))
    }

    return MeetingKnowledgeDiff(changes: changes)
  }

  /// Tasks created by this record. Kept as its own call because a task has no
  /// evidence row of its own.
  static func taskChanges(_ tasks: [MeetingKnowledgeTask], currentMeetingID: UUID?) -> [MeetingKnowledgeDiff.Change] {
    guard currentMeetingID != nil else { return [] }
    return tasks.prefix(12).map { task in
      var value = task.title
      var details: [String] = []
      if let assignee = task.assignee, !assignee.isEmpty { details.append(assignee) }
      if let due = task.due { details.append(due.formatted(.dateTime.month().day())) }
      if !details.isEmpty { value += "（\(details.joined(separator: "・"))）" }
      return MeetingKnowledgeDiff.Change(
        id: "task:" + task.id.uuidString, kind: .newTask,
        subject: "タスク", value: value, previousValue: nil, reason: nil,
        date: .now, sourceID: nil, audioStartTime: nil)
    }
  }
}
