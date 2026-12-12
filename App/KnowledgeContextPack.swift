import Foundation

/// One bounded, permission-checked selection of the knowledge layer. Ask AI,
/// generated documents and folder agents read through this pack instead of
/// each deciding what the folder holds; the pack keeps the scope and the
/// revision it was built from, so a caller can refuse it after the evidence
/// moved.
struct KnowledgeContextPack: Sendable {
  var scope: KnowledgeScope
  var revision: Int
  /// Readable items inside the scope, including a proposal. `lines` is what an
  /// answer reads; `items` is what an artifact groups by kind.
  var items: [KnowledgeItem]
  /// Events and evidence narrowed to the same items, so a change from another
  /// folder cannot slip into the context.
  var events: [KnowledgeEvent]
  var evidence: [KnowledgeEvidence]
  var lines: [KnowledgeContextLine]
  /// Items that survived rendering with a citation, plus every original they
  /// cite. Used to invalidate an answer mid-request.
  var itemIDs: Set<UUID>
  var sourceIDs: Set<UUID>

  var isEmpty: Bool { lines.isEmpty }

  func isCurrent(at revision: Int) -> Bool { revision == self.revision }
}

/// Builds the pack from rows the caller already resolved for the workspace and
/// purpose. The builder itself applies only the scope rule, so it stays usable
/// from a host check without a model or a store.
enum KnowledgeContextPackBuilder {
  static func make(items: [KnowledgeItem], events: [KnowledgeEvent],
                   evidence: [KnowledgeEvidence], scope: KnowledgeScope,
                   questionWords: Set<String>, revision: Int,
                   now: Date = .now) -> KnowledgeContextPack {
    guard !scope.isEmpty else {
      return KnowledgeContextPack(scope: scope, revision: revision, items: [],
                                  events: [], evidence: [], lines: [],
                                  itemIDs: [], sourceIDs: [])
    }
    let scopedItems = items.filter(scope.allows)
    let scopedIDs = Set(scopedItems.map(\.id))
    let evidenceIDs = Set(scopedItems.flatMap(\.evidenceIDs))
    let scopedEvidence = evidence.filter { evidenceIDs.contains($0.id) }
    let scopedEvents = events.filter { scopedIDs.contains($0.knowledgeItemID) }
    let lines = KnowledgeContextBuilder.lines(
      items: scopedItems, events: scopedEvents, evidence: scopedEvidence,
      questionWords: questionWords, now: now)

    var itemIDs: Set<UUID> = []
    var sourceIDs: Set<UUID> = []
    for line in lines {
      if let id = line.itemID { itemIDs.insert(id) }
      sourceIDs.formUnion(line.sourceIDs)
    }
    return KnowledgeContextPack(
      scope: scope, revision: revision, items: scopedItems,
      events: scopedEvents, evidence: scopedEvidence, lines: lines,
      itemIDs: itemIDs, sourceIDs: sourceIDs)
  }
}
