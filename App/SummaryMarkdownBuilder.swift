import Foundation

/// Composes already-extracted facts without inventing content for a profile.
/// Semantic extraction stays in the engines; this layer only arranges facts.
enum SummaryMarkdownBuilder {
  static func build(template: SummaryTemplateChoice, input: MeetingSummaryInput,
                    headline: String, overview: String, topics: [SummaryTopic]) -> String {
    let ordered: [SummaryTopic]
    if input.preferences.displayOrder == .importance, template != .builtIn(.detailedMinutes) {
      ordered = topics.enumerated().sorted {
        let left = $0.element.decisions.count + $0.element.actions.count
        let right = $1.element.decisions.count + $1.element.actions.count
        return left == right ? $0.offset < $1.offset : left > right
      }.map(\.element)
    } else {
      ordered = topics.sorted { $0.startTime < $1.startTime }
    }
    let decisions = unique(topics.flatMap(\.decisions))
    let questions = unique(topics.flatMap(\.questions))
    let includesActions: Bool = if case .market(let market) = template { market.includesActions } else { true }
    let actions = includesActions ? SummaryResponseParser.deduplicated(topics.flatMap(\.actions)) : []
    let reserved = Set((decisions + questions + actions.map(\.title)).map(textKey))
    var seen = reserved
    if !overview.isEmpty { seen.insert(textKey(overview)) }
    var lines = ["# \(headline)"]
    if !overview.isEmpty { lines += ["", overview] }
    for topic in ordered {
      let points = unique(topic.points + topic.concerns).filter { point in
        seen.insert(textKey(point)).inserted || topic.relations.contains { $0.target == .point && $0.parent == point }
      }
      guard !points.isEmpty else { continue }
      let location = template == .builtIn(.detailedMinutes) && input.duration > 0
        ? "[\(MemoraFormat.duration(topic.startTime))-\(MemoraFormat.duration(topic.endTime))] " : ""
      lines += ["", "## \(location)\(topic.title)"]
      lines += SummaryRelationMarkdown.bullets(points, relations: topic.relations, target: .point)
    }
    let relations = topics.flatMap(\.relations)
    var decisionLines: [String] = []
    if !decisions.isEmpty {
      decisionLines = ["", "## 決定事項"] + SummaryRelationMarkdown.bullets(decisions, relations: relations)
    }
    var actionLines: [String] = []
    if !actions.isEmpty {
      actionLines = ["", "## 次のアクション"]
      for action in actions {
        var metadata: [String] = []
        if let owner = SummaryActionItem.normalized(action.owner) { metadata.append("担当: " + owner) }
        if let due = SummaryActionItem.normalized(action.due) { metadata.append("期限: " + due) }
        let suffix = metadata.isEmpty ? "" : "（" + metadata.joined(separator: " / ") + "）"
        actionLines.append("- [ ] \(action.title)\(suffix)")
        if !action.detail.isEmpty, action.detail != action.title { actionLines.append("  " + action.detail) }
      }
    }
    let questionLines = questions.isEmpty ? [] : ["", "## 決まっていないこと"] + questions.map { "- " + $0 }
    let orderedSections: [SummaryPreferences.SectionKey: [String]] = [
      .decisions: decisionLines,
      .tasks: actionLines,
      .questions: questionLines
    ]
    for key in SummaryPreferences.normalizedSectionOrder(input.preferences.sectionOrder) {
      lines += orderedSections[key] ?? []
    }
    return SummaryResponseParser.generatedMarkdown(lines.joined(separator: "\n"))
  }

  /// Keeps the three known sections in the saved order when an engine wrote
  /// them itself. Other headings, preamble and surrounding text stay in place.
  static func reorderSections(in markdown: String, order: [SummaryPreferences.SectionKey]) -> String {
    let paragraphs = splitSections(in: markdown)
    let keyed = paragraphs.sections.enumerated().compactMap { index, section -> (Int, SummaryPreferences.SectionKey)? in
      guard let key = sectionKey(section.heading) else { return nil }
      return (index, key)
    }
    guard keyed.count > 1 else { return markdown }
    let keys = SummaryPreferences.normalizedSectionOrder(order)
    let currentOrder = keyed.map(\.1)
    let wantedOrder = keys.filter { key in currentOrder.contains(key) }
    var orderedSections: [MarkdownSection] = []
    for key in wantedOrder {
      orderedSections += keyed.filter { $0.1 == key }.map { paragraphs.sections[$0.0] }
    }
    guard orderedSections.count == keyed.count else { return markdown }
    let orderedKeys = wantedOrder.flatMap { key in Array(repeating: key, count: keyed.filter { $0.1 == key }.count) }
    guard orderedKeys != currentOrder else { return markdown }
    var sections = paragraphs.sections
    for (slot, section) in zip(keyed.map(\.0), orderedSections) {
      sections[slot] = section
    }
    return compose(preamble: paragraphs.preamble, sections: sections)
  }

  private struct MarkdownSection {
    var heading: String
    var text: String
  }

  private struct SplitMarkdown {
    var preamble: String
    var sections: [MarkdownSection]
  }

  private static func splitSections(in markdown: String) -> SplitMarkdown {
    let lines = markdown.components(separatedBy: "\n")
    var preamble: [String] = []
    var sections: [(heading: String, lines: [String])] = []
    var currentHeading: String?
    var currentLines: [String] = []
    var fence: String?
    for line in lines {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
        let marker = String(trimmed.prefix(3))
        if fence == nil { fence = marker } else if fence == marker { fence = nil }
      }
      if fence == nil, line.hasPrefix("## ") {
        if let heading = currentHeading {
          sections.append((heading, currentLines))
        } else {
          preamble = currentLines
        }
        currentHeading = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
        currentLines = [line]
      } else {
        currentLines.append(line)
      }
    }
    if let heading = currentHeading {
      sections.append((heading, currentLines))
    } else {
      preamble = currentLines
    }
    return SplitMarkdown(
      preamble: trimmedBlock(preamble),
      sections: sections.map { MarkdownSection(heading: $0.heading, text: trimmedBlock($0.lines)) }
    )
  }

  private static func trimmedBlock(_ lines: [String]) -> String {
    var copy = lines
    while let first = copy.first, first.trimmingCharacters(in: .whitespaces).isEmpty { copy.removeFirst() }
    while let last = copy.last, last.trimmingCharacters(in: .whitespaces).isEmpty { copy.removeLast() }
    return copy.joined(separator: "\n")
  }

  private static func compose(preamble: String, sections: [MarkdownSection]) -> String {
    var parts: [String] = []
    if !preamble.isEmpty { parts.append(preamble) }
    parts += sections.map(\.text).filter { !$0.isEmpty }
    return parts.joined(separator: "\n\n")
  }

  private static func sectionKey(_ heading: String) -> SummaryPreferences.SectionKey? {
    let text = heading.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "　", with: "")
    let questionLabels = ["決まっていないこと", "まだ決まっていないこと", "未決事項", "未決定事項", "未解決事項", "未解決の問い", "オープンクエスチョン",
                          "確認が必要なこと", "まだ決まっていないこと", "未確定のこと"]
    if questionLabels.contains(where: { text.contains($0) }) { return .questions }
    let decisionLabels = ["決定事項", "主要な決定事項", "決まったこと", "約束したこと", "決定と合意"]
    if decisionLabels.contains(where: { text.contains($0) }) { return .decisions }
    let actionLabels = ["アクション", "予定アクション", "今後の予定", "次にやること", "次にすること", "次の行動", "やること"]
    if actionLabels.contains(where: { text.contains($0) }) { return .tasks }
    return nil
  }

  private static func unique(_ items: [String]) -> [String] {
    var seen = Set<String>()
    return items.filter { SummaryActionItem.normalized($0) != nil && seen.insert(textKey($0)).inserted }
  }

  private static func textKey(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
