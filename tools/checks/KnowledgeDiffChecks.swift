import Foundation

/// A meeting diff must show what changed and nothing else: a repeated decision
/// is not new even though its evidence moved to the newer record, an answered
/// question is not carried, and a section stays empty when it has nothing to say.
@main
struct KnowledgeDiffChecks {
  static func main() {
    let current = UUID()
    let previous = UUID()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let previousDate = now.addingTimeInterval(-7 * 24 * 3600)
    let currentEvidence = evidence(source: current, excerpt: "新しい決定")
    let previousEvidence = evidence(source: previous, excerpt: "前回の決定")

    let repeatedNow = item(kind: .decision, key: "l2:decision:予算", value: "予算は500万円",
                           evidence: currentEvidence)
    let fresh = item(kind: .decision, key: "l2:decision:リリース日", value: "1月10日に決定",
                     evidence: currentEvidence)
    let oldDecision = item(kind: .decision, key: "l2:decision:会場", value: "会議室A",
                           evidence: previousEvidence)
    let proposal = item(kind: .decision, key: "l2:decision:公開範囲", value: "全社に公開",
                        status: .proposed, evidence: currentEvidence)
    let question = item(kind: .openQuestion, key: "q-open", value: "認証方式をどうするか",
                        status: .unresolved, evidence: currentEvidence)
    let newQuestion = item(kind: .openQuestion, key: "q-new", value: "監査ログの保存期間",
                           status: .unresolved, evidence: currentEvidence)
    let carriedBefore = item(kind: .openQuestion, key: "q-carry", value: "公開範囲をどうするか",
                             status: .unresolved, evidence: previousEvidence)
    let resolvedBefore = item(kind: .openQuestion, key: "q-resolved", value: "旧APIの廃止時期",
                              status: .resolved, evidence: previousEvidence)
    let risk = item(kind: .risk, key: "r1", value: "認証基盤の遅延", evidence: currentEvidence)

    func established(_ item: KnowledgeItem, at date: Date,
                     evidence: KnowledgeEvidence) -> KnowledgeEvent {
      KnowledgeEvent(knowledgeItemID: item.id, eventType: .established,
                     newValue: item.currentValue, effectiveAt: date,
                     evidenceIDs: [evidence.id], origin: .summaryExtraction)
    }
    let contradicted = KnowledgeEvent(
      knowledgeItemID: proposal.id, eventType: .contradicted,
      previousValue: "社内に限定", newValue: proposal.currentValue,
      effectiveAt: now, evidenceIDs: [currentEvidence.id], origin: .transcriptExtraction,
      reason: "取引先の要望")
    let resolved = KnowledgeEvent(
      knowledgeItemID: question.id, eventType: .resolved,
      previousValue: question.currentValue, newValue: "OAuthに決定",
      effectiveAt: now, evidenceIDs: [currentEvidence.id], origin: .summaryExtraction)
    let reopened = KnowledgeEvent(
      knowledgeItemID: question.id, eventType: .reopened,
      previousValue: "OAuthに決定", newValue: "方式を再検討",
      effectiveAt: now, evidenceIDs: [currentEvidence.id], origin: .transcriptExtraction)

    let events = [
      established(repeatedNow, at: previousDate, evidence: previousEvidence),
      established(fresh, at: now, evidence: currentEvidence),
      established(oldDecision, at: previousDate, evidence: previousEvidence),
      established(question, at: previousDate, evidence: previousEvidence),
      established(newQuestion, at: now, evidence: currentEvidence),
      established(carriedBefore, at: previousDate, evidence: previousEvidence),
      established(resolvedBefore, at: previousDate, evidence: previousEvidence),
      established(risk, at: now, evidence: currentEvidence),
      contradicted, resolved, reopened
    ]
    let items = [repeatedNow, oldDecision, fresh, proposal, question, newQuestion,
                 carriedBefore, resolvedBefore, risk]
    let diff = MeetingKnowledgeDiffBuilder.diff(
      currentSourceIDs: [current], previousSourceIDs: [previous],
      currentDate: now, previousDate: previousDate,
      items: items, events: events, evidence: [currentEvidence, previousEvidence])

    precondition(diff.changes(of: [.newDecision]).contains { $0.value == "1月10日に決定" })
    precondition(!diff.changes(of: [.newDecision]).contains { $0.value == "予算は500万円" },
                 "a reaffirmed decision was reported as new")
    precondition(!diff.changes(of: [.newDecision]).contains { $0.value == "会議室A" },
                 "a previous meeting's decision appeared as new")

    let changed = diff.changes(of: [.changedDecision])
    precondition(changed.count == 1)
    precondition(changed[0].previousValue == "社内に限定")
    precondition(changed[0].reason == "取引先の要望")

    precondition(diff.changes(of: [.resolvedQuestion]).count == 1)
    precondition(diff.changes(of: [.reopenedQuestion]).count == 1)

    precondition(diff.changes(of: [.carriedQuestion]).contains { $0.value == "公開範囲をどうするか" })
    precondition(!diff.changes(of: [.carriedQuestion]).contains { $0.value == "旧APIの廃止時期" },
                 "an already resolved question was carried")
    precondition(!diff.changes(of: [.carriedQuestion]).contains { $0.value == "認証方式をどうするか" },
                 "a question answered in this meeting was carried")

    precondition(diff.changes(of: [.newRisk]).count == 1)
    precondition(diff.changes(of: [.newOpenQuestion]).count == 1)
    precondition(diff.changes(of: [.newOpenQuestion]).first?.value == "監査ログの保存期間")

    // A resolution cites the meeting that answered it, so a different record
    // does not claim the answer.
    let elsewhere = MeetingKnowledgeDiffBuilder.diff(
      currentSourceIDs: [UUID()], previousSourceIDs: [previous],
      currentDate: now, previousDate: previousDate,
      items: items, events: events, evidence: [currentEvidence, previousEvidence])
    precondition(elsewhere.changes(of: [.resolvedQuestion]).isEmpty)

    // Tasks are attached only to the record that created them.
    let tasks = [
      MeetingKnowledgeTask(id: UUID(), title: "仕様を更新する", assignee: "田中", due: nil),
      MeetingKnowledgeTask(id: UUID(), title: "見積を依頼する", assignee: nil, due: nil)
    ]
    precondition(MeetingKnowledgeDiffBuilder.taskChanges(tasks, currentMeetingID: nil).isEmpty)
    let taskChanges = MeetingKnowledgeDiffBuilder.taskChanges(tasks, currentMeetingID: current)
    precondition(taskChanges.count == 2)
    precondition(taskChanges[0].value.contains("田中"))
    print("KnowledgeDiffChecks: passed (new vs repeated after reaffirmation, change with reason, resolution scoped, carried excluded when resolved, tasks scoped)")
  }

  static func evidence(source: UUID, excerpt: String) -> KnowledgeEvidence {
    KnowledgeEvidence(sourceType: .meeting, sourceID: source, excerpt: excerpt,
                      sourceRevision: "r1", extractionVersion: KnowledgeLayer.extractionVersion)
  }

  static func item(kind: KnowledgeKind, key: String, value: String,
                   status: KnowledgeStatus = .active,
                   evidence: KnowledgeEvidence) -> KnowledgeItem {
    KnowledgeItem(kind: kind, subjectKey: key, subject: value, currentValue: value,
                  status: status, origin: .summaryExtraction,
                  effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                  evidenceIDs: [evidence.id], sourceIDs: [evidence.sourceID])
  }
}
