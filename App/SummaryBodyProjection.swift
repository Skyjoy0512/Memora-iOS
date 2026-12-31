import Foundation

/// Hides the three generated summary sections that are already shown above the
/// body, but only when their contents match the visible lists exactly. The
/// visible projection is what the editor draws; every commit is merged back
/// into the full stored markdown so no section is ever dropped by a save.
struct SummaryBodyProjection {
  private struct Section {
    var heading: String
    var text: String
  }

  private struct Parsed {
    var preamble: String
    var sections: [Section]
  }

  private let original: Parsed
  private let hiddenIndices: Set<Int>
  private let hiddenSections: [Section]
  let displayMarkdown: String

  var hasHiddenSections: Bool { !hiddenIndices.isEmpty }

  static func make(markdown: String, meeting: Meeting, tasks: [MemoraTask]) -> Self {
    let parsed = parse(markdown)
    var hidden = Set<Int>()
    for (index, section) in parsed.sections.enumerated() {
      guard let key = sectionKey(section.heading),
            matches(section, key: key, meeting: meeting, tasks: tasks) else { continue }
      hidden.insert(index)
    }
    // A summary that only repeats the sections shown above stays readable and
    // editable in the body instead of becoming an empty placeholder.
    if hidden.count == parsed.sections.count, !parsed.sections.isEmpty {
      hidden.removeAll()
    }
    let visible = parsed.sections.enumerated().filter { !hidden.contains($0.offset) }.map(\.element)
    return Self(
      original: parsed,
      hiddenIndices: hidden,
      hiddenSections: parsed.sections.enumerated().filter { hidden.contains($0.offset) }.map(\.element),
      displayMarkdown: compose(preamble: parsed.preamble, sections: visible)
    )
  }

  /// Reattaches the hidden sections to the edited visible document. When the
  /// structure stayed the same they return to their original slots; if the
  /// visible section count changed they are appended so nothing is lost.
  func merging(editedDisplay: String) -> String {
    guard hasHiddenSections else { return editedDisplay }
    if hiddenSections.allSatisfy({ !$0.text.isEmpty && editedDisplay.contains($0.text) }) { return editedDisplay }
    let edited = Self.parse(editedDisplay)
    let expectedVisible = original.sections.count - hiddenIndices.count
    guard edited.sections.count == expectedVisible else {
      let hiddenText = hiddenSections.map(\.text).filter { !$0.isEmpty }
      let visibleText = editedDisplay.trimmingCharacters(in: .newlines)
      return ([visibleText] + hiddenText).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
    var sections: [Section] = []
    var visibleIndex = 0
    for index in original.sections.indices {
      if hiddenIndices.contains(index) {
        sections.append(original.sections[index])
      } else {
        sections.append(edited.sections[visibleIndex])
        visibleIndex += 1
      }
    }
    return Self.compose(preamble: edited.preamble, sections: sections)
  }

  /// The text before the first heading, and everything from it on. The lists
  /// of a note stand between the two, so each part is edited on its own.
  var displayParts: (lead: String, rest: String) {
    let parsed = Self.parse(displayMarkdown)
    return (parsed.preamble, Self.compose(preamble: "", sections: parsed.sections))
  }

  func merging(editedLead lead: String) -> String {
    merging(editedDisplay: Self.joined(lead, displayParts.rest))
  }

  func merging(editedRest rest: String) -> String {
    merging(editedDisplay: Self.joined(displayParts.lead, rest))
  }

  /// A lead that is only the document's title has nothing to read.
  static func hasWords(_ lead: String) -> Bool {
    lead.components(separatedBy: "\n").contains { line in
      let line = line.trimmingCharacters(in: .whitespaces)
      return !line.isEmpty && !line.hasPrefix("# ")
    }
  }

  private static func joined(_ lead: String, _ rest: String) -> String {
    [lead, rest].map { $0.trimmingCharacters(in: .newlines) }.filter { !$0.isEmpty }.joined(separator: "\n\n")
  }

  private static func parse(_ markdown: String) -> Parsed {
    let lines = markdown.components(separatedBy: "\n")
    var preamble: [String] = []
    var sections: [Section] = []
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
          sections.append(Section(heading: heading, text: trimmedBlock(currentLines)))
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
      sections.append(Section(heading: heading, text: trimmedBlock(currentLines)))
    } else {
      preamble = currentLines
    }
    return Parsed(preamble: trimmedBlock(preamble), sections: sections)
  }

  private static func trimmedBlock(_ lines: [String]) -> String {
    var copy = lines
    while let first = copy.first, first.trimmingCharacters(in: .whitespaces).isEmpty { copy.removeFirst() }
    while let last = copy.last, last.trimmingCharacters(in: .whitespaces).isEmpty { copy.removeLast() }
    return copy.joined(separator: "\n")
  }

  private static func compose(preamble: String, sections: [Section]) -> String {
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

  private static func matches(_ section: Section, key: SummaryPreferences.SectionKey,
                              meeting: Meeting, tasks: [MemoraTask]) -> Bool {
    let lines = section.text.components(separatedBy: "\n").dropFirst()
    let meaningful = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    guard !meaningful.isEmpty else { return false }
    let items = meaningful.compactMap { itemText(String($0), key: key) }
    guard items.count == meaningful.count else { return false }
    switch key {
    case .decisions:
      guard !meeting.decisions.isEmpty else { return false }
      return normalized(items) == normalized(meeting.decisions)
    case .questions:
      guard !meeting.openQuestions.isEmpty else { return false }
      return normalized(items) == normalized(meeting.openQuestions)
    case .tasks:
      guard !tasks.isEmpty else { return false }
      return normalized(items) == normalized(tasks.map(\.title)) || normalized(items.map(stripActionMetadata)) == normalized(tasks.map(\.title))
    }
  }

  private static func itemText(_ line: String, key: SummaryPreferences.SectionKey) -> String? {
    var value = line.trimmingCharacters(in: .whitespaces)
    if value.hasPrefix("- [ ] ") || value.hasPrefix("- [x] ") || value.hasPrefix("- [X] ") {
      value = String(value.dropFirst(6))
    } else if value.hasPrefix("- ") || value.hasPrefix("* ") || value.hasPrefix("+ ") {
      value = String(value.dropFirst(2))
    } else if value.hasPrefix("・") || value.hasPrefix("•") {
      value = String(value.dropFirst())
    } else if let dot = numberedPrefixEnd(value) {
      value = String(value[dot...])
    } else {
      return nil
    }
    value = value.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    return key == .tasks ? stripActionMetadata(value) : value
  }

  private static func numberedPrefixEnd(_ value: String) -> String.Index? {
    let digits = value.prefix { $0.isASCII && $0.isNumber }
    guard !digits.isEmpty else { return nil }
    let markerIndex = value.index(value.startIndex, offsetBy: digits.count)
    let rest = value[markerIndex...]
    guard let first = rest.first, first == "." || first == "．" || first == ")" else { return nil }
    return value.index(after: markerIndex)
  }

  private static func stripActionMetadata(_ value: String) -> String {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let open = trimmed.lastIndex(of: "（") ?? trimmed.lastIndex(of: "("),
          trimmed.hasSuffix("）") || trimmed.hasSuffix(")") else { return trimmed }
    let suffix = String(trimmed[open...])
    guard suffix.contains("担当") || suffix.contains("期限") else { return trimmed }
    return String(trimmed[..<open]).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func normalized(_ values: [String]) -> [String] {
    values.map { value in
      value.trimmingCharacters(in: .whitespacesAndNewlines)
        .split(whereSeparator: \.isWhitespace)
        .joined(separator: " ")
    }
  }
}
