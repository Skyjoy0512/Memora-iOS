import Foundation

/// Counts and recent changes for one scope, derived from the stored items. The
/// scope is a set of originals; an item that belongs to several folders is
/// counted once because the item itself is stored once.
struct KnowledgeProjection: Equatable, Sendable {
  var decisionCount = 0
  var openQuestionCount = 0
  var reviewCandidateCount = 0
  var recentChangeCount = 0
  /// Items whose evidence includes an original outside the scope are excluded,
  /// so a projection never shows more than its sources allow.
  static let recentChangeWindow: TimeInterval = 7 * 24 * 60 * 60

  var isEmpty: Bool {
    decisionCount == 0 && openQuestionCount == 0 && reviewCandidateCount == 0 && recentChangeCount == 0
  }

  var compactLabel: String? {
    var parts: [String] = []
    if decisionCount > 0 { parts.append("意思決定\(decisionCount)件") }
    if openQuestionCount > 0 { parts.append("未解決\(openQuestionCount)件") }
    if reviewCandidateCount > 0 { parts.append("確認候補\(reviewCandidateCount)件") }
    return parts.isEmpty ? nil : parts.joined(separator: "・")
  }

  static func make(items: [KnowledgeItem], events: [KnowledgeEvent],
                   sourceIDs: Set<UUID>, now: Date = .now) -> KnowledgeProjection {
    guard !sourceIDs.isEmpty else { return KnowledgeProjection() }
    var projection = KnowledgeProjection()
    var countedItems: Set<UUID> = []
    for item in items {
      guard item.isCurrent, !Set(item.sourceIDs).isDisjoint(with: sourceIDs) else { continue }
      switch item.kind {
      case .decision:
        projection.decisionCount += 1
      case .openQuestion:
        if item.status == .unresolved { projection.openQuestionCount += 1 }
      default:
        break
      }
      if item.reviewState == .unreviewed { projection.reviewCandidateCount += 1 }
      countedItems.insert(item.id)
    }
    projection.recentChangeCount = events.filter { event in
      countedItems.contains(event.knowledgeItemID)
        && now.timeIntervalSince(event.effectiveAt) <= Self.recentChangeWindow
    }.count
    return projection
  }

  /// A projection inside an explicit scope. The scope decides both which items
  /// belong and which history is visible, so a shared source cannot widen it.
  static func make(items: [KnowledgeItem], events: [KnowledgeEvent],
                   scope: KnowledgeScope, evidenceByID: [UUID: KnowledgeEvidence],
                   now: Date = .now) -> KnowledgeProjection {
    let scopedItems = scope.items(from: items)
    var projection = make(items: scopedItems, events: [], sourceIDs: scope.sourceIDs, now: now)
    let ids = Set(scopedItems.map(\.id))
    projection.recentChangeCount = events.filter { event in
      ids.contains(event.knowledgeItemID)
        && scope.allows(event, evidenceByID: evidenceByID)
        && now.timeIntervalSince(event.effectiveAt) <= Self.recentChangeWindow
    }.count
    return projection
  }
}
