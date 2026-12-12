import Foundation

/// One subject in the decision ledger or the open-question ledger. The current
/// answer is kept apart from proposals and from history, so a changed or
/// withdrawn value is never shown as if it were still current.
struct KnowledgeLedgerEntry: Identifiable, Equatable {
  var id: String
  var subject: String
  var current: KnowledgeItem?
  var proposals: [KnowledgeItem]
  var history: [KnowledgeItem]

  /// What the entry says today. A proposal is only shown when nothing is
  /// currently established, and is labelled as a proposal by the view.
  var currentValue: String {
    current?.currentValue ?? proposals.first?.currentValue ?? history.first?.currentValue ?? ""
  }

  var latestDate: Date {
    current?.effectiveAt ?? proposals.first?.effectiveAt ?? history.first?.effectiveAt ?? .distantPast
  }
}

enum KnowledgeLedger {
  /// Groups items by their topic key. Rejected candidates are omitted: the
  /// ledger is a record of the work, not a queue of rejected suggestions.
  static func entries(items: [KnowledgeItem], kind: KnowledgeKind) -> [KnowledgeLedgerEntry] {
    let relevant = items.filter { $0.kind == kind && $0.reviewState != .rejected }
    var groups: [String: [KnowledgeItem]] = [:]
    for item in relevant {
      let key = item.subjectKey?.trimmingCharacters(in: .whitespacesAndNewlines)
      let groupKey = key.flatMap { $0.isEmpty ? nil : $0 } ?? "item:" + item.id.uuidString
      groups[groupKey, default: []].append(item)
    }
    return groups.map { key, values in
      let current = values.filter { $0.isCurrent && $0.status != .proposed }
        .max { $0.effectiveAt < $1.effectiveAt }
      let proposals = values.filter { $0.isCurrent && $0.status == .proposed }
        .sorted { $0.effectiveAt > $1.effectiveAt }
      let history = values.filter { !$0.isCurrent }
        .sorted { $0.effectiveAt > $1.effectiveAt }
      let subject = current?.subject ?? proposals.first?.subject ?? values.first?.subject ?? ""
      return KnowledgeLedgerEntry(id: key, subject: subject, current: current,
                                  proposals: proposals, history: history)
    }
    .sorted { $0.latestDate > $1.latestDate }
  }
  /// Candidates the person rejected. They stay out of the ordinary ledger and
  /// out of later automatic offers, but the person can still read them and put
  /// one back if it was a mistake.
  static func rejectedEntries(items: [KnowledgeItem], kind: KnowledgeKind) -> [KnowledgeLedgerEntry] {
    let rejected = items.filter { $0.kind == kind && $0.reviewState == .rejected }
    var groups: [String: [KnowledgeItem]] = [:]
    for item in rejected {
      let key = item.subjectKey?.trimmingCharacters(in: .whitespacesAndNewlines)
      let groupKey = key.flatMap { $0.isEmpty ? nil : $0 } ?? "item:" + item.id.uuidString
      groups[groupKey, default: []].append(item)
    }
    return groups.map { key, values in
      KnowledgeLedgerEntry(
        id: "rejected:" + key,
        subject: values.first?.subject ?? "",
        current: nil,
        proposals: [],
        history: values.sorted { $0.effectiveAt > $1.effectiveAt })
    }
    .sorted { $0.latestDate > $1.latestDate }
  }

}
