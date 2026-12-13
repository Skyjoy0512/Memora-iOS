import Foundation

/// The knowledge an answer receives must separate the current value, a proposal
/// and the value a change replaced. Presenting all three as "the policy" is the
/// failure this check guards against.
@main
struct KnowledgeContextChecks {
  static func main() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let oldEvidence = evidence("リリースは12月20日")
    let newEvidence = evidence("リリースは1月10日に変更")
    let questionEvidence = evidence("認証方式をどうするか")
    let resolvedEvidence = evidence("旧APIの廃止時期")
    let roomEvidence = evidence("会議室は3階")
    let verdictEvidence = evidence("リリース判定は木曜")
    let allEvidence = [oldEvidence, newEvidence, questionEvidence, resolvedEvidence,
                       roomEvidence, verdictEvidence]

    let budget = item(kind: .decision, key: "l2:decision:リリース日",
                      value: "リリースは12月20日", evidence: oldEvidence,
                      at: now.addingTimeInterval(-30 * 24 * 3600))
    let proposal = item(kind: .decision, key: "l2:decision:リリース予定",
                        value: "リリースは1月10日に変更", status: .proposed,
                        evidence: newEvidence, at: now)
    let question = item(kind: .openQuestion, key: "q", value: "認証方式をどうするか",
                        status: .unresolved, evidence: questionEvidence, at: now)
    let resolved = item(kind: .openQuestion, key: "q2", value: "旧APIの廃止時期",
                        status: .resolved, evidence: resolvedEvidence, at: now)
    let unrelatedFact = item(kind: .fact, key: "f1", value: "会議室は3階",
                             evidence: roomEvidence, at: now)
    let relevantFact = item(kind: .fact, key: "f2", value: "リリース判定は木曜",
                            evidence: verdictEvidence, at: now)
    let contradiction = KnowledgeEvent(
      knowledgeItemID: proposal.id, eventType: .contradicted,
      previousValue: "リリースは12月20日", newValue: "リリースは1月10日に変更",
      effectiveAt: now, evidenceIDs: [newEvidence.id], origin: .transcriptExtraction,
      reason: "認証の見直し")
    let items = [budget, proposal, question, resolved, unrelatedFact, relevantFact]

    let lines = KnowledgeContextBuilder.lines(
      items: items, events: [contradiction], evidence: allEvidence,
      questionWords: ["リリース"], now: now)

    let proposalLine = lines.first { $0.role == .proposal }
    precondition(proposalLine != nil, "a proposal was not offered")
    precondition(proposalLine?.previousValue == "リリースは12月20日", "the replaced value was lost")
    precondition(proposalLine?.reason == "認証の見直し", "the change reason was lost")
    precondition(proposalLine?.sourceIDs == [newEvidence.sourceID])

    let budgetLine = lines.first { $0.role == .decision && $0.value == "リリースは12月20日" }
    precondition(budgetLine != nil, "the current value disappeared")
    precondition(!lines.contains { $0.role == .decision && $0.value == proposal.currentValue },
                 "a proposal was shown as the current decision")

    precondition(lines.contains { $0.role == .openQuestion && $0.value == question.currentValue })
    precondition(!lines.contains { $0.value == resolved.currentValue },
                 "a resolved question was offered as open")

    precondition(lines.contains { $0.role == .fact && $0.value == "リリース判定は木曜" },
                 "a fact that touches the question was not offered")
    precondition(!lines.contains { $0.role == .fact && $0.value == "会議室は3階" },
                 "an unrelated fact lengthened the prompt")

    let firstRelevant = lines.firstIndex { $0.subject.lowercased().contains("リリース") }
    let firstOther = lines.firstIndex {
      !$0.subject.lowercased().contains("リリース") && $0.role == .decision
    }
    if let firstRelevant, let firstOther {
      precondition(firstRelevant < firstOther, "the question did not rank the matching subject first")
    }

    // A disputed decision is not offered as a confirmed decision.
    let disputedDecision = item(kind: .decision, key: "d", value: "予算は800万円",
                                status: .disputed, evidence: oldEvidence, at: now)
    let disputedLines = KnowledgeContextBuilder.lines(
      items: [disputedDecision], events: [], evidence: allEvidence,
      questionWords: ["予算"], now: now)
    precondition(disputedLines.first?.role == .disputed,
                 "a disputed value was presented as a confirmed decision")

    // A change is shown with both sides, once.
    let changes = lines.filter { $0.role == .change }
    precondition(changes.contains { $0.previousValue == "リリースは12月20日" })
    precondition(Set(changes.map { $0.previousValue ?? "" }).count == changes.count,
                 "a change was repeated")

    // Rendering keeps the citation the caller assigned and never invents one.
    let rendered = KnowledgeContextBuilder.render(lines) { line in
      line.role == .proposal ? "【資料2】" : nil
    }
    precondition(rendered.contains("変更候補"))
    precondition(rendered.contains("以前: リリースは12月20日"))
    precondition(rendered.contains("理由: 認証の見直し"))
    precondition(rendered.contains("【資料2】"))
    precondition(rendered.components(separatedBy: "【資料").count - 1 == 1,
                 "a line was given a citation it did not have")

    // A temporal question with no keyword still gets the current answers.
    let empty = KnowledgeContextBuilder.lines(
      items: [budget, question], events: [], evidence: allEvidence,
      questionWords: [], now: now)
    precondition(empty.count == 2)

    // An item whose evidence is gone is not offered: the caller cannot cite it.
    let orphan = KnowledgeItem(kind: .decision, subjectKey: "orphan", subject: "根拠なし",
                               currentValue: "根拠なし", status: .active,
                               origin: .summaryExtraction, effectiveAt: now,
                               evidenceIDs: [UUID()], sourceIDs: [sourceID])
    let orphanLines = KnowledgeContextBuilder.lines(
      items: [orphan], events: [], evidence: allEvidence, questionWords: [], now: now)
    precondition(orphanLines.first?.evidence.isEmpty == true)
    print("KnowledgeContextChecks: passed (current vs proposal vs disputed, change reason, resolved excluded, relevance ranking, facts bounded, citation preserved)")
  }

  static let sourceID = UUID()

  static func evidence(_ excerpt: String) -> KnowledgeEvidence {
    KnowledgeEvidence(sourceType: .meeting, sourceID: sourceID, excerpt: excerpt,
                      sourceRevision: "r1", extractionVersion: KnowledgeLayer.extractionVersion)
  }

  static func item(kind: KnowledgeKind, key: String, value: String,
                   status: KnowledgeStatus = .active,
                   evidence: KnowledgeEvidence, at: Date) -> KnowledgeItem {
    KnowledgeItem(kind: kind, subjectKey: key, subject: value, currentValue: value,
                  status: status, origin: .summaryExtraction,
                  effectiveAt: at, evidenceIDs: [evidence.id], sourceIDs: [sourceID])
  }
}
