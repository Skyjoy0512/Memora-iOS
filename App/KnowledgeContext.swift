import Foundation

/// One line of knowledge offered to an answer. It carries what the claim says,
/// what it replaced and the originals that support it, so the answer can cite a
/// stored record and the caller can re-check permission immediately before the
/// request is sent.
struct KnowledgeContextLine: Equatable, Sendable {
  enum Role: String, Sendable {
    case decision
    case openQuestion
    case proposal
    case risk
    case change
    case disputed
    case fact
  }

  var role: Role
  var itemID: UUID?
  var subject: String
  var value: String
  var previousValue: String?
  var reason: String?
  var date: Date
  var evidence: [KnowledgeEvidence]

  var sourceIDs: [UUID] {
    var seen: Set<UUID> = []
    return evidence.map(\.sourceID).filter { seen.insert($0).inserted }
  }
}

/// Builds the knowledge block an answer receives. It selects by the question,
/// keeps the current value apart from a proposal, and shows a change with the
/// value it replaced rather than presenting the latest sentence as the policy
/// the project always had.
enum KnowledgeContextBuilder {
  static let maximumLines = 24
  static let maximumFacts = 5
  static let historyWindow: TimeInterval = 180 * 24 * 60 * 60

  static func lines(items: [KnowledgeItem], events: [KnowledgeEvent],
                    evidence: [KnowledgeEvidence], questionWords: Set<String>,
                    now: Date = .now) -> [KnowledgeContextLine] {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for row in evidence { evidenceByID[row.id] = row }
    // Group once: the loop below asks about one item at a time, and scanning
    // the whole event list per item made a large layer quadratic.
    var latestContradiction: [UUID: KnowledgeEvent] = [:]
    for event in events where event.eventType == .contradicted {
      if let existing = latestContradiction[event.knowledgeItemID],
         existing.effectiveAt >= event.effectiveAt { continue }
      latestContradiction[event.knowledgeItemID] = event
    }
    var itemByID: [UUID: KnowledgeItem] = [:]
    for item in items { itemByID[item.id] = item }
    let current = items.filter(\.isCurrent)

    func score(_ item: KnowledgeItem) -> Int {
      let subject = item.subject.lowercased()
      let value = item.currentValue.lowercased()
      var score = 0
      for word in questionWords where word.count >= 2 {
        if subject.contains(word) { score += 3 }
        if value.contains(word) { score += 2 }
      }
      if item.reviewState == .confirmed { score += 1 }
      return score
    }

    func rows(for item: KnowledgeItem) -> [KnowledgeEvidence] {
      Array(item.evidenceIDs.compactMap { evidenceByID[$0] }.prefix(4))
    }

    let ranked = current.sorted { lhs, rhs in
      let left = score(lhs), right = score(rhs)
      if left != right { return left > right }
      return lhs.effectiveAt > rhs.effectiveAt
    }
    var lines: [KnowledgeContextLine] = []
    var factCount = 0

    for item in ranked {
      guard lines.count < maximumLines else { break }
      let role: KnowledgeContextLine.Role
      switch item.kind {
      case .decision, .commitment:
        if item.status == .proposed {
          role = .proposal
        } else if item.status == .disputed {
          role = .disputed
        } else {
          role = .decision
        }
      case .openQuestion, .issue:
        if item.status == .disputed {
          role = .disputed
        } else {
          role = item.status == .unresolved ? .openQuestion : .change
        }
      case .risk:
        role = .risk
      case .proposal:
        role = .proposal
      default:
        // A fact that does not touch the question would only lengthen the
        // prompt. A disputed one is worth naming because it needs review.
        if item.status == .disputed {
          role = .disputed
        } else if score(item) > 0, factCount < maximumFacts {
          role = .fact
          factCount += 1
        } else {
          continue
        }
      }
      let history = latestContradiction[item.id]
      lines.append(KnowledgeContextLine(
        role: role,
        itemID: item.id,
        subject: item.subject,
        value: item.currentValue,
        previousValue: role == .proposal ? history?.previousValue : nil,
        reason: history?.reason,
        date: item.effectiveAt,
        evidence: rows(for: item)))
    }

    // Recent changes inside the window, newest first. A resolved question keeps
    // its answer rather than disappearing.
    let changes = events
      .filter { event in
        now.timeIntervalSince(event.effectiveAt) <= historyWindow
          && [.updated, .resolved, .reopened, .contradicted].contains(event.eventType)
          && !(event.previousValue ?? "").isEmpty
      }
      .sorted { $0.effectiveAt > $1.effectiveAt }
      .prefix(6)
    var seenChanges: Set<String> = []
    for event in changes {
      guard let item = itemByID[event.knowledgeItemID] else { continue }
      let value = event.newValue ?? item.currentValue
      let token = event.knowledgeItemID.uuidString + "\u{1F}" + value
      guard seenChanges.insert(token).inserted else { continue }
      lines.append(KnowledgeContextLine(
        role: .change, itemID: item.id, subject: item.subject, value: value,
        previousValue: event.previousValue, reason: event.reason,
        date: event.effectiveAt, evidence: rows(for: item)))
    }
    return lines
  }

  static let header = "現在の知識（記録から抽出した内容。変更候補はまだ確定していません）:"

  /// One rendered line, without the header. Kept separate so the caller can
  /// give each line the number of the record it already sent.
  static func renderLine(_ line: KnowledgeContextLine, citation: String?) -> String {
    let subject = line.subject.trimmingCharacters(in: .whitespacesAndNewlines)
    let label: String
    switch line.role {
    case .decision: label = "決定"
    case .openQuestion: label = "決まっていないこと"
    case .proposal: label = "変更候補"
    case .risk: label = "リスク"
    case .change: label = "変更"
    case .disputed: label = "要確認"
    case .fact: label = "事実"
    }
    var text = "- \(label)「\(subject)」: \(line.value)"
    if let previous = line.previousValue, !previous.isEmpty {
      text += "（以前: \(previous)）"
    }
    if let reason = line.reason, !reason.isEmpty {
      text += "（理由: \(reason)）"
    }
    if let citation { text += " " + citation }
    return text
  }

  /// The block itself. `citation` returns the marker for one line, so the
  /// caller keeps one numbering with the records already sent.
  static func render(_ lines: [KnowledgeContextLine],
                     citation: (KnowledgeContextLine) -> String?) -> String {
    guard !lines.isEmpty else { return "" }
    return ([header] + lines.map { renderLine($0, citation: citation($0)) })
      .joined(separator: "\n")
  }
}
