import Foundation

/// What the folder's derived knowledge adds to a document search: a few subject
/// phrases the question clearly names, and a small boost for the originals that
/// support them. It never replaces the lexical search; it only lets a subject
/// the folder already knows reach chunks whose wording differs.
struct ProjectKnowledgeSearchSupport: Sendable {
  var expansions: [String] = []
  var boosts: [ProjectCitation.Target: Double] = [:]

  var isEmpty: Bool { expansions.isEmpty && boosts.isEmpty }
}

enum ProjectKnowledgeSearchSupportBuilder {
  static let maximumExpansions = 6
  static let maximumPhraseLength = 60
  static let maximumBoost = 1.0

  /// Only a current item whose subject or value the question actually names is
  /// used. One long shared word (リリース) is enough; two short words are
  /// required otherwise, so a generic 会議/資料 overlap adds nothing.
  static func support(items: [KnowledgeItem], evidence: [KnowledgeEvidence],
                      questionWords: Set<String>, limit: Int = maximumExpansions)
    -> ProjectKnowledgeSearchSupport {
    let words = questionWords.filter { $0.count >= 2 }
    guard !words.isEmpty, limit > 0 else { return ProjectKnowledgeSearchSupport() }

    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for row in evidence { evidenceByID[row.id] = row }

    struct Match {
      var subject: String
      var count: Int
      var boost: Double
      var targets: [ProjectCitation.Target]
    }
    var matches: [Match] = []
    for item in items where item.isCurrent {
      let text = item.subject + " " + item.currentValue
      let matched = words.filter { text.localizedCaseInsensitiveContains($0) }
      let hasLongWord = matched.contains { $0.count >= 4 }
      guard matched.count >= 2 || hasLongWord else { continue }
      let subject = item.subject.trimmingCharacters(in: .whitespacesAndNewlines)
      guard subject.count >= 3, subject.count <= maximumPhraseLength else { continue }
      var targets: [ProjectCitation.Target] = []
      var seen: Set<ProjectCitation.Target> = []
      for id in item.evidenceIDs {
        guard let row = evidenceByID[id] else { continue }
        let target: ProjectCitation.Target
        switch row.sourceType {
        case .meeting: target = .meeting(row.sourceID)
        case .source: target = .source(row.sourceID)
        case .document, .task, .person: continue
        }
        if seen.insert(target).inserted { targets.append(target) }
      }
      guard !targets.isEmpty else { continue }
      let boost = min(maximumBoost, 0.4 + Double(max(0, matched.count - 1)) * 0.15)
      matches.append(Match(subject: subject, count: matched.count,
                           boost: boost, targets: targets))
    }

    // Stronger overlap first; the subject breaks a tie so a store that returns
    // rows in another order produces the same expansions.
    matches.sort { left, right in
      left.count == right.count ? left.subject < right.subject : left.count > right.count
    }
    var result = ProjectKnowledgeSearchSupport()
    var seenSubjects: Set<String> = []
    for match in matches {
      if result.expansions.count < limit, seenSubjects.insert(match.subject).inserted {
        result.expansions.append(match.subject)
      }
      for target in match.targets {
        result.boosts[target] = max(result.boosts[target] ?? 0, match.boost)
      }
    }
    return result
  }
}
