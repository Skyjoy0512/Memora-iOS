import Foundation

/// One current knowledge line a folder agent may read, with the citation that
/// opens its original through the project chat's existing citation list.
struct ProjectKnowledgeLine {
  var text: String
  var citation: ProjectCitation
}

extension MemoraModel {
  /// The knowledge a folder may use to broaden its own document search. Only
  /// readable current subjects reach it, and only the subject phrases and the
  /// supporting originals; no record text is added to the query.
  func projectKnowledgeSearchSupport(projectID: UUID, question: String,
                                     purpose: RecordAccessPolicy.Purpose)
    -> ProjectKnowledgeSearchSupport {
    guard isKnowledgeLoaded, !knowledgeLoadFailed, space(id: projectID) != nil else {
      return ProjectKnowledgeSearchSupport()
    }
    let scope = knowledgeScope(forFolder: projectID)
    guard !scope.isEmpty else { return ProjectKnowledgeSearchSupport() }
    let items = readableKnowledge(knowledgeItems, scope: scope, purpose: purpose)
    guard !items.isEmpty else { return ProjectKnowledgeSearchSupport() }
    return ProjectKnowledgeSearchSupportBuilder.support(
      items: items, evidence: knowledgeEvidence,
      questionWords: Set(Self.questionWords(in: question)))
  }

  /// The folder's current knowledge, bounded and permission-checked. The
  /// citation always points at a meeting or source the project agent is
  /// already allowed to read, so the existing evidence check still applies to
  /// what the agent is told.
  func projectKnowledgeLines(projectID: UUID, question: String,
                             kind: KnowledgeKind? = nil,
                             purpose: RecordAccessPolicy.Purpose = .cloudAI,
                             limit: Int = 12) -> [ProjectKnowledgeLine] {
    guard isKnowledgeLoaded, !knowledgeLoadFailed, space(id: projectID) != nil else {
      return []
    }
    let scope = knowledgeScope(forFolder: projectID)
    var items = readableKnowledge(knowledgeItems, scope: scope, purpose: purpose)
    if let kind { items = items.filter { $0.kind == kind } }
    guard !items.isEmpty else { return [] }

    let pack = knowledgeContextPack(scope: scope, question: question,
                                    purpose: purpose, items: items)
    guard pack.isCurrent(at: knowledgeContentRevision) else { return [] }
    let lines = pack.lines
    let cloud = purpose == .cloudAI
    var result: [ProjectKnowledgeLine] = []
    var seen: Set<String> = []

    for line in lines {
      guard result.count < limit else { break }
      guard let evidence = line.evidence.first(where: { row in
        switch row.sourceType {
        case .meeting:
          projectEvidenceAllowed(.meeting(row.sourceID), projectID: projectID, cloud: cloud)
        case .source:
          projectEvidenceAllowed(.source(row.sourceID), projectID: projectID, cloud: cloud)
        default:
          false
        }
      }) else { continue }

      let target: ProjectCitation.Target
      let title: String
      switch evidence.sourceType {
      case .meeting:
        guard let meeting = meeting(id: evidence.sourceID) else { continue }
        target = .meeting(evidence.sourceID)
        title = meeting.displayTitle
      case .source:
        guard let source = source(id: evidence.sourceID) else { continue }
        target = .source(evidence.sourceID)
        title = source.title
      default:
        continue
      }

      let key = target.identifier.uuidString + "\u{1F}"
        + KnowledgeEvidenceRule.normalized(evidence.excerpt)
      guard seen.insert(key).inserted else { continue }
      let citation = ProjectCitation(
        target: target, title: title, excerpt: evidence.excerpt,
        page: evidence.page, time: evidence.audioStartTime,
        recordedAt: evidence.recordedAt)
      result.append(ProjectKnowledgeLine(
        text: KnowledgeContextBuilder.renderLine(line, citation: nil),
        citation: citation))
    }
    return result
  }
}
