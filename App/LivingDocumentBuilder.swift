import Foundation

/// Which reading a generated document is meant for. The sections differ, but
/// every line still comes from stored knowledge; nothing is composed by a model.
enum LivingDocumentMode: String, Sendable {
  case overview
  case onboarding
  case weekly
}

struct LivingDocumentDraft: Equatable, Sendable {
  var title: String
  var markdown: String
  var itemIDs: [UUID]
  var sourceIDs: [UUID]

  var isEmpty: Bool { markdown.isEmpty }
}

/// Turns a folder's current knowledge into a document draft. It never writes
/// over a document the person edited: the caller stores the draft as a new
/// document, so the older one keeps its own revisions.
enum LivingDocumentBuilder {
  static func make(mode: LivingDocumentMode, folderName: String,
                   items: [KnowledgeItem], events: [KnowledgeEvent],
                   evidence: [KnowledgeEvidence], recordTitles: [UUID: String],
                   peopleNames: [UUID: String] = [:], tasks: [MeetingKnowledgeTask] = [],
                   now: Date = .now) -> LivingDocumentDraft {
    let current = items.filter(\.isCurrent)
    let decisions = current.filter(\.isEffectiveDecision)
      .sorted { $0.effectiveAt > $1.effectiveAt }
    let proposals = current.filter(\.isProposal)
    let disputed = current.filter { $0.status == .disputed }
    let questions = current.filter { $0.kind == .openQuestion && $0.status == .unresolved }
    let risks = current.filter { $0.kind == .risk }
    let weekAgo = now.addingTimeInterval(-7 * 24 * 60 * 60)
    let recentChanges = events.filter { event in
      event.effectiveAt >= weekAgo
        && [.updated, .contradicted, .resolved, .reopened].contains(event.eventType)
        && !(event.previousValue ?? "").isEmpty
    }.sorted { $0.effectiveAt > $1.effectiveAt }

    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for row in evidence { evidenceByID[row.id] = row }
    var sourceIDs: [UUID] = []
    var seenSources: Set<UUID> = []
    for item in items {
      for id in item.evidenceIDs {
        guard let row = evidenceByID[id], seenSources.insert(row.sourceID).inserted else { continue }
        sourceIDs.append(row.sourceID)
      }
    }

    var lines: [String] = []
    let title: String
    switch mode {
    case .overview:
      title = "\(folderName) の現在"
      lines.append("# \(title)")
      lines.append("")
      lines.append("記録から作成した現在の状況です。\(dateLabel(now))時点。")
      appendSection("いまの状況", to: &lines, body: summaryLines(
        decisions: decisions, questions: questions, risks: risks, changes: recentChanges))
    case .onboarding:
      title = "\(folderName) を引き継ぐための資料"
      lines.append("# \(title)")
      lines.append("")
      lines.append("記録から作成した下書きです。共有する前に、機密情報と個人情報が含まれていないか確認してください。")
      appendSection("背景と目的", to: &lines, body: decisions.prefix(4).map {
        "- \($0.currentValue)"
      })
      appendSection("これまでの主な決定", to: &lines, body: decisionLines(decisions))
      appendSection("いま決まっていないこと", to: &lines, body: questionLines(questions))
      appendSection("注意すべきリスク", to: &lines, body: risks.map { "- \($0.currentValue)" })
    case .weekly:
      title = "今週の変化 — \(folderName)"
      lines.append("# \(title)")
      lines.append("")
      lines.append("\(dateLabel(weekAgo))〜\(dateLabel(now)) の記録から作成しました。")
      appendSection("決まったこと", to: &lines, body: decisionLines(
        decisions.filter { $0.effectiveAt >= weekAgo }))
      appendSection("方針変更", to: &lines, body: recentChanges.map(changeLine))
      appendSection("解決した課題", to: &lines, body: events.filter {
        $0.eventType == .resolved && $0.effectiveAt >= weekAgo
      }.map { event in
        let item = items.first { $0.id == event.knowledgeItemID }
        return "- \(item?.subject ?? "課題"): \(event.newValue ?? "")"
      })
      appendSection("止まっている課題", to: &lines, body: questionLines(questions))
      appendSection("次の対応", to: &lines, body: tasks.prefix(8).map { task in
        var line = "- \(task.title)"
        if let assignee = task.assignee, !assignee.isEmpty { line += "（\(assignee)）" }
        if let due = task.due { line += " 期限 \(dateLabel(due))" }
        return line
      })
    }
    appendSection("決まっていないこと", to: &lines, body: mode == .weekly ? [] : questionLines(questions))
    appendSection("提案中の変更", to: &lines, body: proposals.map { item in
      "- \(item.subject): \(item.currentValue)（まだ確定していません）"
    })
    appendSection("確認が必要な項目", to: &lines, body: disputed.map { item in
      "- \(item.subject): \(item.currentValue)（根拠の確認が必要です）"
    })
    appendSection("リスク", to: &lines, body: mode == .overview ? risks.map { "- \($0.currentValue)" } : [])
    appendSection("最近の変更", to: &lines, body: mode == .overview ? recentChanges.map(changeLine) : [])

    let people = peopleNames.values.sorted()
    appendSection("関係者", to: &lines, body: people.map { "- \($0)" })
    let sources = sourceIDs.compactMap { id in
      recordTitles[id].map { "- 「\($0)」" }
    }
    appendSection("主な記録", to: &lines, body: sources)

    let markdown = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    return LivingDocumentDraft(title: title, markdown: markdown,
                               itemIDs: items.map(\.id), sourceIDs: sourceIDs)
  }

  private static func summaryLines(decisions: [KnowledgeItem], questions: [KnowledgeItem],
                                   risks: [KnowledgeItem],
                                   changes: [KnowledgeEvent]) -> [String] {
    var lines: [String] = []
    if let latest = decisions.first {
      lines.append("- 直近の決定：\(latest.currentValue)（\(dateLabel(latest.effectiveAt))）")
    }
    if !questions.isEmpty {
      lines.append("- 決まっていないこと：\(questions.count)件")
    }
    if !risks.isEmpty {
      lines.append("- リスク：\(risks.count)件")
    }
    if !changes.isEmpty {
      lines.append("- 直近7日の変更：\(changes.count)件")
    }
    return lines
  }

  private static func decisionLines(_ items: [KnowledgeItem]) -> [String] {
    items.prefix(10).map { "- \($0.currentValue)（\(dateLabel($0.effectiveAt))）" }
  }

  private static func questionLines(_ items: [KnowledgeItem]) -> [String] {
    items.prefix(10).map { "- \($0.currentValue)" }
  }

  private static func changeLine(_ event: KnowledgeEvent) -> String {
    var line = "- \(dateLabel(event.effectiveAt)): \(event.previousValue ?? "") → \(event.newValue ?? "")"
    if let reason = event.reason, !reason.isEmpty { line += "（理由：\(reason)）" }
    return line
  }

  private static func appendSection(_ title: String, to lines: inout [String], body: [String]) {
    guard !body.isEmpty else { return }
    lines.append("")
    lines.append("## \(title)")
    lines.append(contentsOf: body)
  }

  static func dateLabel(_ date: Date) -> String {
    date.formatted(.dateTime.year().month().day().locale(Locale(identifier: "ja_JP")))
  }
}
