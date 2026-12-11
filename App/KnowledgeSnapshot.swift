import Foundation

/// Everything the Intelligence Layer has derived, in memory. No original is
/// copied here: an item names its evidence, and the evidence names the original.
struct KnowledgeSnapshot: Equatable, Codable, Sendable {
  var items: [KnowledgeItem] = []
  var evidence: [KnowledgeEvidence] = []
  var events: [KnowledgeEvent] = []
  var relationships: [KnowledgeRelationship] = []
  var jobs: [KnowledgeExtractionJob] = []

  var isEmpty: Bool {
    items.isEmpty && evidence.isEmpty && events.isEmpty && relationships.isEmpty && jobs.isEmpty
  }

  /// Drops references that do not resolve, so a damaged package or a deleted
  /// original cannot leave a claim looking supported. Rows themselves are left
  /// untouched in storage; this is the view the app is allowed to use.
  func sanitized() -> KnowledgeSnapshot {
    var result = self
    result.evidence = evidence.filter { $0.isWellFormed }
    let evidenceIDs = Set(result.evidence.map(\.id))

    var knownItems: Set<UUID> = []
    result.items = items.compactMap { item in
      guard var value = item.validated() else { return nil }
      value.evidenceIDs = value.evidenceIDs.filter { evidenceIDs.contains($0) }
      if value.evidenceIDs.isEmpty, value.origin != .userEdit {
        value.status = .disputed
        value.reviewState = .unreviewed
      }
      guard knownItems.insert(value.id).inserted else { return nil }
      return value
    }
    result.events = events.filter { event in
      knownItems.contains(event.knowledgeItemID) && event.isValid
    }
    let eventIDs = Set(result.events.map(\.id))
    for index in result.items.indices {
      result.items[index].eventIDs = result.items[index].eventIDs.filter { eventIDs.contains($0) }
    }
    result.relationships = relationships.filter { relationship in
      relationship.isValid && knownItems.contains(relationship.fromID) && knownItems.contains(relationship.toID)
    }
    // One job per input, newest wins. A job that was running when the app
    // stopped stays as it is; `canStart` decides whether its lease expired.
    var jobsByKey: [String: KnowledgeExtractionJob] = [:]
    for job in jobs {
      if let existing = jobsByKey[job.key], existing.requestedAt > job.requestedAt { continue }
      jobsByKey[job.key] = job
    }
    result.jobs = jobsByKey.values.sorted { $0.requestedAt < $1.requestedAt }
    return result
  }

  func item(_ id: UUID) -> KnowledgeItem? { items.first { $0.id == id } }
  func evidence(_ ids: [UUID]) -> [KnowledgeEvidence] { evidence.filter { ids.contains($0.id) } }
  func events(for itemID: UUID) -> [KnowledgeEvent] {
    events.filter { $0.knowledgeItemID == itemID }.sorted { $0.effectiveAt < $1.effectiveAt }
  }
}
