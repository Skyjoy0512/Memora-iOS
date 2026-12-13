import Foundation

/// A generated document is a reading of stored knowledge, not a new source.
/// It must not present a proposal as a decision, must not draw empty sections,
/// and must keep the dates it was built from.
@main
struct LivingDocumentChecks {
  static func main() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let source = UUID()
    let evidenceRow = KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                        excerpt: "予算は500万円", sourceRevision: "r1",
                                        extractionVersion: KnowledgeLayer.extractionVersion)
    let decision = item(kind: .decision, key: "d1", value: "予算は500万円で承認",
                        evidence: evidenceRow, at: now)
    let proposal = item(kind: .decision, key: "d2", value: "会場はBに変更",
                        status: .proposed, evidence: evidenceRow, at: now)
    let question = item(kind: .openQuestion, key: "q1", value: "公開範囲をどうするか",
                        status: .unresolved, evidence: evidenceRow, at: now)
    let disputed = item(kind: .decision, key: "d3", value: "公開日は3月に決定",
                        status: .disputed, evidence: evidenceRow, at: now)
    let old = item(kind: .decision, key: "d0", value: "旧方式を採用",
                   status: .superseded, evidence: evidenceRow, at: now.addingTimeInterval(-400 * 24 * 3600))
    let change = KnowledgeEvent(
      knowledgeItemID: decision.id, eventType: .updated,
      previousValue: "予算は400万円", newValue: decision.currentValue,
      effectiveAt: now.addingTimeInterval(-2 * 24 * 3600), evidenceIDs: [evidenceRow.id],
      origin: .transcriptExtraction, reason: "見積の更新")
    let oldChange = KnowledgeEvent(
      knowledgeItemID: decision.id, eventType: .updated,
      previousValue: "予算は300万円", newValue: "予算は400万円",
      effectiveAt: now.addingTimeInterval(-30 * 24 * 3600), evidenceIDs: [evidenceRow.id],
      origin: .transcriptExtraction)

    let overview = LivingDocumentBuilder.make(
      mode: .overview, folderName: "新製品", items: [decision, proposal, disputed, question, old],
      events: [change, oldChange], evidence: [evidenceRow],
      recordTitles: [source: "週次定例"], peopleNames: [UUID(): "田中"], now: now)
    precondition(overview.title.contains("新製品"))
    precondition(overview.markdown.contains("予算は500万円で承認"))
    precondition(overview.markdown.contains("変更候補") || overview.markdown.contains("提案中の変更"))
    precondition(overview.markdown.contains("まだ確定していません"))
    let proposalLines = overview.markdown.components(separatedBy: "\n")
      .filter { $0.contains("会場はBに変更") }
    precondition(!proposalLines.isEmpty)
    precondition(proposalLines.allSatisfy { $0.contains("まだ確定していません") },
                 "a proposal was also presented as a current decision")
    precondition(overview.markdown.contains("確認が必要な項目"))
    precondition(overview.markdown.contains("公開日は3月に決定"))
    let disputedLines = overview.markdown.components(separatedBy: "\n")
      .filter { $0.contains("公開日は3月に決定") }
    precondition(!disputedLines.isEmpty)
    precondition(disputedLines.allSatisfy { $0.contains("根拠の確認が必要です") },
                 "a disputed value was presented as a confirmed decision")
    precondition(overview.markdown.contains("公開範囲をどうするか"))
    precondition(!overview.markdown.contains("旧方式を採用"), "a superseded value entered the document")
    precondition(overview.markdown.contains("見積の更新"))
    precondition(!overview.markdown.contains("予算は300万円"),
                 "an old change outside the window entered the overview")
    precondition(overview.markdown.contains("「週次定例」"))
    precondition(overview.sourceIDs == [source])

    // Only real sections. An empty folder produces nothing at all.
    let headings = overview.markdown.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }
    precondition(headings.count >= 3)
    for heading in headings {
      let name = heading.replacingOccurrences(of: "## ", with: "")
      precondition(!name.isEmpty)
    }
    let empty = LivingDocumentBuilder.make(
      mode: .overview, folderName: "空", items: [], events: [], evidence: [],
      recordTitles: [:], now: now)
    precondition(empty.markdown.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }.isEmpty)

    // A handover document says it may contain confidential material.
    let onboarding = LivingDocumentBuilder.make(
      mode: .onboarding, folderName: "新製品", items: [decision, question],
      events: [change], evidence: [evidenceRow], recordTitles: [source: "週次定例"], now: now)
    precondition(onboarding.markdown.contains("共有する前に"))
    precondition(onboarding.markdown.contains("これまでの主な決定"))
    precondition(onboarding.markdown.contains("いま決まっていないこと"))

    // A weekly review only takes the last seven days.
    let weekly = LivingDocumentBuilder.make(
      mode: .weekly, folderName: "新製品", items: [decision, question],
      events: [change, oldChange], evidence: [evidenceRow],
      recordTitles: [source: "週次定例"],
      tasks: [MeetingKnowledgeTask(id: UUID(), title: "見積を更新", assignee: "田中", due: nil)],
      now: now)
    precondition(weekly.markdown.contains("見積の更新"))
    precondition(!weekly.markdown.contains("予算は300万円"), "an old change entered the week")
    precondition(weekly.markdown.contains("次の対応"))
    precondition(weekly.markdown.contains("見積を更新"))
    print("LivingDocumentChecks: passed (current only, proposal labelled, no empty sections, window respected, handover notice, weekly scope)")
  }

  static func item(kind: KnowledgeKind, key: String, value: String,
                   status: KnowledgeStatus = .active,
                   evidence: KnowledgeEvidence, at: Date) -> KnowledgeItem {
    KnowledgeItem(kind: kind, subjectKey: key, subject: value, currentValue: value,
                  status: status, origin: .summaryExtraction, effectiveAt: at,
                  evidenceIDs: [evidence.id], sourceIDs: [evidence.sourceID])
  }
}
