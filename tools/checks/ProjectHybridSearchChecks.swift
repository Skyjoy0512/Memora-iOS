import Foundation

/// Hybrid search adds a folder's own subjects to retrieval and lets freshness,
/// a page/time location and that support order equally matching chunks. The
/// lexical score stays in charge, and a target outside the permission set never
/// enters, even when it is boosted.
@main
struct ProjectHybridSearchChecks {
  static func main() {
    supportChecks()
    rankingChecks()
    print("ProjectHybridSearchChecks: passed (subject expansion gated, current only, supporting targets only, bounded and deterministic; lexical score first, freshness/location/knowledge break ties, disallowed boosted target excluded)")
  }

  static func supportChecks() {
    let a = UUID(), b = UUID(), c = UUID(), doc = UUID()
    let releaseEvidence = evidence(.meeting, a)
    let budgetEvidence = evidence(.source, b)
    let staleEvidence = evidence(.meeting, c)
    let documentEvidence = evidence(.document, doc)
    let release = item(kind: .decision, key: "release", subject: "リリース日",
                       value: "1月10日", evidence: releaseEvidence, sources: [a])
    let budget = item(kind: .decision, key: "budget", subject: "予算",
                      value: "500万円", evidence: budgetEvidence, sources: [b])
    let auth = item(kind: .fact, key: "auth", subject: "認証基盤",
                    value: "OAuthを使う", evidence: releaseEvidence, sources: [a])
    let stale = item(kind: .decision, key: "stale", subject: "リリース日",
                     value: "12月20日", status: .superseded,
                     evidence: staleEvidence, sources: [c])
    let documentOnly = item(kind: .fact, key: "doc", subject: "設計書の場所",
                            value: "共有ドライブ", evidence: documentEvidence, sources: [doc])
    let items = [release, budget, auth, stale, documentOnly]
    let evidenceRows = [releaseEvidence, budgetEvidence, staleEvidence, documentEvidence]

    let support = ProjectKnowledgeSearchSupportBuilder.support(
      items: items, evidence: evidenceRows,
      questionWords: ["リリース日", "リリース", "認証基盤", "予算"])
    precondition(support.expansions.contains("リリース日"))
    precondition(support.expansions.contains("認証基盤"))
    precondition(!support.expansions.contains("予算"), "a two-character-only subject was expanded")
    precondition(!support.expansions.contains("設計書の場所"), "a document-only subject was expanded")
    precondition(support.boosts[.meeting(a)] != nil, "the meeting behind the subject was not boosted")
    precondition(support.boosts[.source(b)] == nil, "a weak subject boosted its source")
    precondition(support.boosts[.meeting(c)] == nil, "a superseded item boosted its record")
    precondition(support.boosts[.document(doc)] == nil, "a document target was boosted")
    precondition(support.boosts[.meeting(a)]! >= 0.5, "a two-word match gave a weak boost")

    // A single long word is enough; a single short word is not.
    let longOnly = ProjectKnowledgeSearchSupportBuilder.support(
      items: [auth], evidence: evidenceRows, questionWords: ["認証基盤"])
    precondition(longOnly.expansions == ["認証基盤"])
    let shortOnly = ProjectKnowledgeSearchSupportBuilder.support(
      items: [budget], evidence: evidenceRows, questionWords: ["予算"])
    precondition(shortOnly.isEmpty, "a short generic word expanded the query")

    // Bounded, and the same rows give the same order.
    let many = (0..<10).map { index in
      item(kind: .fact, key: "k\(index)", subject: "リリース計画\(index)",
           value: "1月10日", evidence: releaseEvidence, sources: [a])
    }
    let bounded = ProjectKnowledgeSearchSupportBuilder.support(
      items: many, evidence: evidenceRows, questionWords: ["リリース計画"], limit: 3)
    precondition(bounded.expansions.count == 3)
    let again = ProjectKnowledgeSearchSupportBuilder.support(
      items: many, evidence: evidenceRows, questionWords: ["リリース計画"], limit: 3)
    precondition(bounded.expansions == again.expansions)
    precondition(ProjectKnowledgeSearchSupportBuilder.support(
      items: many, evidence: evidenceRows, questionWords: [], limit: 3).isEmpty)
    precondition(ProjectKnowledgeSearchSupportBuilder.support(
      items: many, evidence: evidenceRows, questionWords: ["リリース計画"], limit: 0).isEmpty)
  }

  static func rankingChecks() {
    let project = UUID()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let old = now.addingTimeInterval(-800 * 86_400)
    let fresh = now.addingTimeInterval(-10 * 86_400)
    let base = chunk(project, target: .meeting(UUID()), text: "リリース計画を確認",
                     recordedAt: old)
    let freshChunk = chunk(project, target: .meeting(UUID()), text: "リリース計画を確認",
                           recordedAt: fresh)
    let located = chunk(project, target: .meeting(UUID()), text: "リリース計画を確認",
                        page: 3, recordedAt: old)
    let supported = chunk(project, target: .meeting(UUID()), text: "リリース計画を確認",
                          recordedAt: old)
    let strong = chunk(project, target: .meeting(UUID()),
                       text: "リリース計画 リリース計画 リリース計画", recordedAt: old)
    let denied = chunk(project, target: .meeting(UUID()), text: "リリース計画を確認",
                       recordedAt: fresh)
    let allowed: Set<ProjectCitation.Target> = [
      base.target, freshChunk.target, located.target, supported.target, strong.target
    ]
    let context = ProjectContextBuilder.build(
      question: "リリース計画", projectID: project,
      chunks: [base, freshChunk, located, supported, denied],
      allowed: allowed, characterBudget: 20_000,
      knowledgeBoosts: [supported.target: 1, denied.target: 1], now: now)
    let order = context.used.map(\.target)
    precondition(!order.contains(denied.target), "a disallowed target entered the context")
    precondition(order == [supported.target, freshChunk.target, located.target, base.target],
                 "the equal-match order was not knowledge, freshness, location, plain")

    // A stronger lexical match still wins over a boosted weaker one.
    let lexical = ProjectContextBuilder.build(
      question: "リリース計画", projectID: project,
      chunks: [strong, supported], allowed: allowed, characterBudget: 20_000,
      knowledgeBoosts: [supported.target: 1], now: now)
    precondition(lexical.used.first?.target == strong.target,
                 "a boost outranked a stronger lexical match")

    // Without support, the fresh chunk leads the equal group.
    let noSupport = ProjectContextBuilder.build(
      question: "リリース計画", projectID: project,
      chunks: [base, freshChunk, located], allowed: allowed,
      characterBudget: 20_000, now: now)
    precondition(noSupport.used.first?.target == freshChunk.target)

    // A boosted target whose text does not match is not pulled in.
    let unrelated = chunk(project, target: .meeting(UUID()), text: "予算の確認書",
                          recordedAt: fresh)
    let onlyUnrelated = ProjectContextBuilder.build(
      question: "リリース計画", projectID: project, chunks: [unrelated],
      allowed: [unrelated.target], characterBudget: 20_000,
      knowledgeBoosts: [unrelated.target: 1], now: now)
    precondition(onlyUnrelated.used.isEmpty, "a boost retrieved a chunk with no lexical match")

    // The hint itself is bounded and never negative.
    let hint = ProjectContextBuilder.boost(
      for: supported, knowledgeBoosts: [supported.target: 8], now: now)
    precondition(hint <= 0.6 + 0.25 + 0.75 + 0.000_1)
    precondition(ProjectContextBuilder.boost(
      for: base, knowledgeBoosts: [base.target: -3], now: now) >= 0)
  }

  static func evidence(_ type: KnowledgeSourceType, _ id: UUID) -> KnowledgeEvidence {
    KnowledgeEvidence(sourceType: type, sourceID: id, excerpt: "引用",
                      sourceRevision: "r1", extractionVersion: 1)
  }

  static func item(kind: KnowledgeKind, key: String, subject: String, value: String,
                   status: KnowledgeStatus = .active, evidence: KnowledgeEvidence,
                   sources: [UUID]) -> KnowledgeItem {
    KnowledgeItem(kind: kind, subjectKey: key, subject: subject, currentValue: value,
                  status: status, origin: .summaryExtraction,
                  effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                  evidenceIDs: [evidence.id], sourceIDs: sources)
  }

  static func chunk(_ project: UUID, target: ProjectCitation.Target, text: String,
                    page: Int? = nil, recordedAt: Date?) -> ProjectEvidenceChunk {
    ProjectEvidenceChunk(projectID: project, target: target, title: "資料", text: text,
                         page: page, recordedAt: recordedAt)
  }
}
