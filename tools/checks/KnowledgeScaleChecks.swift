import Foundation

/// Host-scale measurement for the new selection paths. It is not an app-launch
/// or scroll measurement; it shows how the layer's own functions grow with the
/// number of derived items, which is what the index and the bounded selection
/// were changed for.
@main
struct KnowledgeScaleChecks {
  static func main() {
    for count in [100, 1_000, 10_000] {
      let fixture = make(count: count)
      let scope = KnowledgeScope(kind: .global, identifier: "scale",
                                 sourceIDs: fixture.sourceIDs, workspaceID: nil)

      let context = measure("context \(count)") {
        _ = KnowledgeContextBuilder.lines(items: fixture.items, events: fixture.events,
                                          evidence: fixture.evidence,
                                          questionWords: ["予算", "リリース", "会場"],
                                          now: fixture.now)
      }
      let projection = measure("projection \(count)") {
        var byID: [UUID: KnowledgeEvidence] = [:]
        for row in fixture.evidence { byID[row.id] = row }
        _ = KnowledgeProjection.make(items: fixture.items, events: fixture.events,
                                     scope: scope, evidenceByID: byID, now: fixture.now)
      }
      let diff = measure("diff \(count)") {
        _ = MeetingKnowledgeDiffBuilder.diff(
          currentSourceIDs: [fixture.currentSource], previousSourceIDs: [fixture.previousSource],
          currentDate: fixture.now, previousDate: fixture.now.addingTimeInterval(-7 * 24 * 3600),
          items: fixture.items, events: fixture.events, evidence: fixture.evidence)
      }
      print(String(format: "scale %d: context %.2f ms, projection %.2f ms, diff %.2f ms",
                   count, context, projection, diff))
      precondition(context < 1_000 && projection < 1_000 && diff < 1_000,
                   "a selection path became superlinear at \(count) items")
    }
    print("KnowledgeScaleChecks: passed (100 / 1,000 / 10,000 items; bounded selection; host timing only, not app launch or scrolling)")
  }

  struct Fixture {
    var items: [KnowledgeItem]
    var evidence: [KnowledgeEvidence]
    var events: [KnowledgeEvent]
    var sourceIDs: Set<UUID>
    var currentSource: UUID
    var previousSource: UUID
    var now: Date
  }

  static func make(count: Int) -> Fixture {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let previousSource = UUID()
    let currentSource = UUID()
    var items: [KnowledgeItem] = []
    var evidence: [KnowledgeEvidence] = []
    var events: [KnowledgeEvent] = []
    let kinds: [KnowledgeKind] = [.decision, .openQuestion, .fact, .risk, .issue]
    for index in 0..<count {
      let kind = kinds[index % kinds.count]
      let source = index.isMultiple(of: 2) ? currentSource : previousSource
      let row = KnowledgeEvidence(
        sourceType: .meeting, sourceID: source,
        excerpt: "根拠\(index) 予算とリリースの話",
        sourceRevision: "r1", extractionVersion: KnowledgeLayer.extractionVersion)
      evidence.append(row)
      let status: KnowledgeStatus = kind == .openQuestion ? .unresolved
        : (index % 11 == 0 ? .proposed : .active)
      let item = KnowledgeItem(
        kind: kind,
        subjectKey: "topic:\(index % 200)",
        subject: index.isMultiple(of: 3) ? "予算\(index)" : "リリース\(index)",
        currentValue: "決定事項その\(index)を確認した",
        status: status, origin: .summaryExtraction, effectiveAt: now,
        evidenceIDs: [row.id], sourceIDs: [source])
      items.append(item)
      events.append(KnowledgeEvent(
        knowledgeItemID: item.id, eventType: status == .proposed ? .contradicted : .established,
        previousValue: status == .proposed ? "以前の値\(index)" : nil,
        newValue: item.currentValue, effectiveAt: now,
        evidenceIDs: [row.id], origin: .summaryExtraction,
        reason: status == .proposed ? "見直し" : nil))
    }
    return Fixture(items: items, evidence: evidence, events: events,
                   sourceIDs: [previousSource, currentSource],
                   currentSource: currentSource, previousSource: previousSource, now: now)
  }

  static func measure(_ label: String, _ work: () -> Void) -> Double {
    _ = label
    let start = Date()
    work()
    return Date().timeIntervalSince(start) * 1_000
  }
}
