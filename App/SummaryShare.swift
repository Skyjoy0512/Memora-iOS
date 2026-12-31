import Foundation

/// What leaves the app when a record is shared. The person says who it is for;
/// notes meant for one's own side never reach someone outside.
struct SummaryShare: Equatable, Sendable {
  enum Reader: String, CaseIterable, Codable, Sendable {
    /// Was there. Needs what was decided and who does what.
    case attended
    /// Was not there. Needs the reasons too.
    case absent
    /// A customer or another company.
    case outside
  }

  enum Part: String, CaseIterable, Codable, Sendable {
    case overview, changes, decisions, tasks, open, topics, askNext, internalNotes
  }

  enum Form: String, CaseIterable, Codable, Sendable { case mail, chat }

  struct Line: Equatable, Sendable {
    var text: String
    /// Why, or on what condition. Kept under its line, one step in.
    var details: [String] = []
    /// Marked by the person or by the scene as one's own side only.
    var isInternal = false
    /// The picture drawn for this line. Its words go under the line, so a
    /// mail never says the same thing twice.
    var view: SummaryView?
  }

  struct Figure: Equatable, Sendable {
    var label: String
    var value: String
  }

  var title: String
  var date: String
  /// How long and who was there. Only for one's own side.
  var place: String?
  /// The one sentence on the note's cover. It may name who decides or what
  /// something may cost, so it never opens a page for someone outside.
  var headline: String?
  /// The person's own first words. Only a mail to someone outside opens with it.
  var greeting: String?
  var overview: String?
  /// The picture that belongs beside the sentence. It is also one of `views` or
  /// stands under a decision, so a mail has its words.
  var cover: SummaryView? = nil
  var views: [SummaryView] = []
  var decisions: [Line] = []
  var tasks: [Line] = []
  var open: [Line] = []
  var topics: [Line] = []
  /// Figures that were said. They travel with the detailed talk.
  var figures: [Figure] = []
  var askNext: [Line] = []
  var internalNotes: [Line] = []

  /// What each reader needs first. A person turns the rest on.
  static func parts(for reader: Reader) -> Set<Part> {
    switch reader {
    case .attended: [.changes, .decisions, .tasks, .open]
    case .absent: [.overview, .changes, .decisions, .tasks, .open, .topics]
    case .outside: [.overview, .decisions]
    }
  }

  /// The parts to begin with. A note with nothing but text sends its text, so
  /// nobody receives a title alone.
  func startingParts(for reader: Reader) -> Set<Part> {
    let wanted = Self.parts(for: reader).intersection(available)
    guard wanted.isEmpty || (reader == .attended && wanted == [.open]) else { return wanted }
    return wanted.union(available.filter { $0 == .overview || $0 == .topics })
  }

  /// Anything held back, so the sheet can say so before it is sent.
  func heldBack(for reader: Reader) -> [Line] {
    guard reader == .outside else { return internalNotes }
    var lines = internalNotes
    for part in [decisions, tasks, open, topics, askNext] { lines += part.filter(\.isInternal) }
    return lines
  }

  func text(for reader: Reader, form: Form, parts: Set<Part>) -> String {
    var wanted = parts
    // Never by a default or a leftover switch: outside, one's own notes stay.
    if reader == .outside { wanted.remove(.internalNotes) }
    let chosen = Part.allCases.filter(wanted.contains)
    let when = place.flatMap { reader == .outside || $0.isEmpty ? nil : "\(date) · \($0)" } ?? date
    var blocks: [String] = [form == .chat ? "\(title) \(date)" : "\(title)\n\(when)"]
    if reader == .outside, form == .mail, let greeting, !greeting.isEmpty { blocks.append(greeting) }
    for part in chosen {
      switch part {
      case .overview: if let overview, !overview.isEmpty { blocks.append(MarkdownPlainText.make(overview)) }
      case .changes:
        let shown = views.map { form == .chat ? short($0) : SummaryViewText.plain($0) }
        if !shown.isEmpty { blocks.append(shown.joined(separator: form == .chat ? "\n" : "\n\n")) }
      case .topics:
        add(part.title(for: reader), topics)
        if form == .mail, !figures.isEmpty {
          blocks.append((["■ 出てきた数と日"] + figures.map { "・\($0.label)：\($0.value)" }).joined(separator: "\n"))
        }
      case .decisions: add(part.title(for: reader), decisions)
      case .tasks: add(part.title(for: reader), tasks)
      case .open: add(part.title(for: reader), open)
      case .askNext: add(part.title(for: reader), askNext)
      case .internalNotes: add(part.title(for: reader), internalNotes)
      }
    }
    return blocks.joined(separator: "\n\n")

    func add(_ heading: String, _ lines: [Line]) {
      let visible = Self.lines(lines, for: reader, isTalk: heading == Part.topics.title(for: reader))
      guard !visible.isEmpty else { return }
      let rows = visible.flatMap { line -> [String] in
        let picture = line.view.map(SummaryViewText.lines) ?? []
        // A chat keeps to one line each, with the change in brackets.
        if form == .chat {
          return ["・" + MarkdownPlainText.inline(line.text) + (picture.count == 1 ? "（\(picture[0])）" : "")]
        }
        return ["・" + MarkdownPlainText.inline(line.text)] + (picture + line.details).map { "　→ " + MarkdownPlainText.inline($0) }
      }
      blocks.append((["■ " + heading] + rows).joined(separator: "\n"))
    }
  }

  /// The parts this note has something for, in the order they are sent.
  var available: [Part] {
    Part.allCases.filter { part in
      switch part {
      case .overview: overview?.isEmpty == false
      case .changes: !views.isEmpty
      case .decisions: !decisions.isEmpty
      case .tasks: !tasks.isEmpty
      case .open: !open.isEmpty
      case .topics: !topics.isEmpty || !figures.isEmpty
      case .askNext: !askNext.isEmpty
      case .internalNotes: !internalNotes.isEmpty
      }
    }
  }

  /// The same choice as a page or a picture. A part that was switched off is
  /// not in it, whatever the note holds.
  func document(for reader: Reader, parts: Set<Part>) -> SummaryShare {
    func kept(_ part: Part, _ lines: [Line]) -> [Line] {
      parts.contains(part) ? Self.lines(lines, for: reader, isTalk: part == .topics) : []
    }
    var copy = SummaryShare(title: title, date: date, place: reader == .outside ? nil : place,
                            headline: reader == .outside ? nil : headline)
    copy.overview = parts.contains(.overview) ? overview : nil
    copy.cover = nil
    copy.views = parts.contains(.changes) ? views : []
    copy.decisions = kept(.decisions, decisions)
    copy.tasks = kept(.tasks, tasks)
    copy.open = kept(.open, open)
    copy.topics = kept(.topics, topics)
    copy.figures = parts.contains(.topics) ? figures : []
    copy.askNext = kept(.askNext, askNext)
    copy.internalNotes = reader == .outside ? [] : kept(.internalNotes, internalNotes)
    // Only a picture that was chosen goes on the cover, and then it is not said
    // again below. One too wide for the cover stays below as words.
    if let cover, SummaryViewPlacement.fitsCover(cover),
       copy.views.contains(cover) || copy.decisions.contains(where: { $0.view == cover }) {
      copy.cover = cover
      copy.views.removeAll { $0 == cover }
      for index in copy.decisions.indices where copy.decisions[index].view == cover { copy.decisions[index].view = nil }
    }
    return copy
  }

  /// Someone outside reads what was decided, not why one's own side decided it.
  private static func lines(_ lines: [Line], for reader: Reader, isTalk: Bool) -> [Line] {
    guard reader == .outside else { return lines }
    return lines.filter { !$0.isInternal }.map { Line(text: $0.text, details: isTalk ? $0.details : []) }
  }

  private func short(_ view: SummaryView) -> String {
    let lines = SummaryViewText.lines(view)
    return lines.count == 1 ? "\(view.title)（\(lines[0])）" : SummaryViewText.plain(view)
  }
}

extension SummaryShare.Part {
  func title(for reader: SummaryShare.Reader) -> String {
    switch self {
    case .overview: "はじめの説明"
    case .changes: "変わったこと"
    case .decisions: "決まったこと"
    case .tasks: "宿題"
    case .open: "まだ決まっていないこと"
    case .topics: "話したこと"
    case .askNext: reader == .outside ? "教えていただきたいこと" : "まだ聞いていないこと"
    case .internalNotes: "自分のメモ"
    }
  }
}
