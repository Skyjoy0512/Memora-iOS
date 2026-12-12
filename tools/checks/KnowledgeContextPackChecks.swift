import Foundation

/// One pack is read by an answer, a generated document and a folder agent. It
/// must contain only what the scope holds, keep a change from another folder
/// out, and name the revision it was built from.
@main
struct KnowledgeContextPackChecks {
  static func main() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let a = UUID(), b = UUID(), c = UUID()
    let aEvidence = evidence(source: a, "リリースは1月10日")
    let bEvidence = evidence(source: b, "予算は500万円")
    let sharedEvidence = evidence(source: c, "共通の決定")
    let allEvidence = [aEvidence, bEvidence, sharedEvidence]

    let aItem = item(kind: .decision, key: "release", value: "リリースは1月10日",
                     evidence: aEvidence, at: now, sources: [a])
    let bItem = item(kind: .decision, key: "budget", value: "予算は500万円",
                     evidence: bEvidence, at: now, sources: [b])
    let sharedItem = item(kind: .decision, key: "shared", value: "共通の決定",
                          evidence: sharedEvidence, at: now, sources: [c])
    let proposal = item(kind: .decision, key: "release-2", value: "リリースは2月",
                        status: .proposed, evidence: aEvidence, at: now, sources: [a])
    let bChange = KnowledgeEvent(
      knowledgeItemID: bItem.id, eventType: .updated,
      previousValue: "予算は300万円", newValue: "予算は500万円",
      effectiveAt: now, evidenceIDs: [bEvidence.id], origin: .transcriptExtraction)
    let aChange = KnowledgeEvent(
      knowledgeItemID: aItem.id, eventType: .contradicted,
      previousValue: "リリースは12月20日", newValue: "リリースは1月10日",
      effectiveAt: now, evidenceIDs: [aEvidence.id], origin: .transcriptExtraction,
      reason: "認証の遅れ")
    let items = [aItem, bItem, sharedItem, proposal]
    let events = [aChange, bChange]

    let scopeA = KnowledgeScope(kind: .folder, identifier: "A", sourceIDs: [a, c],
                                workspaceID: nil)
    let pack = KnowledgeContextPackBuilder.make(
      items: items, events: events, evidence: allEvidence, scope: scopeA,
      questionWords: ["リリース"], revision: 7, now: now)

    precondition(pack.revision == 7 && pack.isCurrent(at: 7))
    precondition(!pack.isCurrent(at: 8), "a moved layer did not invalidate the pack")
    precondition(pack.items.contains { $0.id == aItem.id })
    precondition(pack.items.contains { $0.id == sharedItem.id },
                 "an item supported by a shared original disappeared")
    precondition(!pack.items.contains { $0.id == bItem.id },
                 "an item from another folder entered the pack")
    precondition(!pack.events.contains { $0.knowledgeItemID == bItem.id },
                 "a change from another folder entered the pack")
    precondition(!pack.evidence.contains { $0.sourceID == b },
                 "evidence from another folder entered the pack")
    precondition(pack.lines.contains { $0.role == .change && $0.reason == "認証の遅れ" })
    precondition(!pack.lines.contains { $0.value == "予算は500万円" })
    precondition(pack.itemIDs.contains(aItem.id))
    precondition(pack.sourceIDs == [a, c], "the cited originals were not reported")
    precondition(pack.sourceIDs.isSubset(of: scopeA.sourceIDs))

    // An artifact reads the same pack and still sees a proposal, labelled by
    // its status rather than mixed into the current decisions.
    precondition(pack.items.contains { $0.id == proposal.id && $0.status == .proposed })

    // An empty scope produces nothing rather than falling back to the layer.
    let empty = KnowledgeContextPackBuilder.make(
      items: items, events: events, evidence: allEvidence,
      scope: .none, questionWords: [], revision: 7, now: now)
    precondition(empty.isEmpty && empty.items.isEmpty && empty.sourceIDs.isEmpty)

    // A stale pack is never given a fresh revision by the caller.
    let stale = KnowledgeContextPackBuilder.make(
      items: items, events: events, evidence: allEvidence, scope: scopeA,
      questionWords: [], revision: 6, now: now)
    precondition(!stale.isCurrent(at: 7))

    // Same rows, same result: the pack does not depend on dictionary ordering.
    let again = KnowledgeContextPackBuilder.make(
      items: items, events: events, evidence: allEvidence, scope: scopeA,
      questionWords: ["リリース"], revision: 7, now: now)
    precondition(pack.lines == again.lines)
    print("KnowledgeContextPackChecks: passed (scope holds shared items only, other folders' items/events/evidence excluded, proposal kept for artifacts, cited originals reported, empty scope refused, stale revision rejected, deterministic)")
  }

  static func evidence(source: UUID, _ excerpt: String) -> KnowledgeEvidence {
    KnowledgeEvidence(sourceType: .meeting, sourceID: source, excerpt: excerpt,
                      sourceRevision: "r1", extractionVersion: KnowledgeLayer.extractionVersion)
  }

  static func item(kind: KnowledgeKind, key: String, value: String,
                   status: KnowledgeStatus = .active, evidence: KnowledgeEvidence,
                   at: Date, sources: [UUID]) -> KnowledgeItem {
    KnowledgeItem(kind: kind, subjectKey: key, subject: value, currentValue: value,
                  status: status, origin: .summaryExtraction,
                  effectiveAt: at, evidenceIDs: [evidence.id], sourceIDs: sources)
  }
}
