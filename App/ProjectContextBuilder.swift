import Foundation

enum ProjectContextBuilder {
  struct Context: Sendable {
    var text: String
    var used: [ProjectCitation]
    var matchedCount: Int
  }

  enum CitationMarker: String {
    case material = "資料"
    case photo = "写真"
  }

  static func split(_ text: String, projectID: UUID, target: ProjectCitation.Target,
                    title: String, page: Int? = nil, time: TimeInterval? = nil,
                    recordedAt: Date? = nil, photo: ProjectCitation.Photo? = nil) -> [ProjectEvidenceChunk] {
    let characters = Array(text.prefix(200_000))
    var chunks: [ProjectEvidenceChunk] = []
    var offset = 0
    while offset < characters.count {
      let end = min(offset + 700, characters.count)
      let body = String(characters[offset..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
      if !body.isEmpty { chunks.append(ProjectEvidenceChunk(projectID: projectID, target: target,
        title: title, text: body, page: page, time: time, recordedAt: recordedAt, photo: photo)) }
      if end == characters.count { break }
      offset = end - 100
    }
    return chunks
  }

  static func build(question: String, projectID: UUID, chunks: [ProjectEvidenceChunk],
                    allowed: Set<ProjectCitation.Target>, characterBudget: Int,
                    selectedTarget: ProjectCitation.Target? = nil, marker: CitationMarker = .material,
                    knowledgeBoosts: [ProjectCitation.Target: Double] = [:],
                    now: Date = .now) -> Context {
    let dated = recordingDateQuery(question)
    let query = dated?.topic ?? question
    let terms = queryGrams(query)
    let topics = query.components(separatedBy: "と").filter { !informativeGrams($0).isEmpty }
    let asksMultipleTopics = topics.count >= 2
    let numbers = numberTokens(query)
    let requiredNumber = !asksMultipleTopics && numbers.count == 1 ? numbers.first.flatMap { $0.count >= 2 ? $0 : nil } : nil
    let latinWords = query.contains(where: { $0.isLetter && !$0.isASCII }) ? Set<String>() : wordTokens(query)
    let usesExplicitContext = selectedTarget != nil || allowsContextFallback(query)
    var seen = Set<ProjectEvidenceChunk>()
    let scoped = chunks.filter { chunk in
      chunk.projectID == projectID && allowed.contains(chunk.target) && (selectedTarget == nil || chunk.target == selectedTarget)
        && (dated.map { dateQuery in
          guard let date = chunk.recordedAt else { return false }
          return date >= dateQuery.interval.start && date < dateQuery.interval.end
        } ?? true)
        && seen.insert(chunk).inserted
    }
    var ranked: [(index: Int, chunk: ProjectEvidenceChunk, lexical: Int,
                  boost: Double, terms: Set<String>)] = []
    var titleTerms: [String: Set<String>] = [:]
    for (index, chunk) in scoped.enumerated() {
      let searchable = chunk.title + " " + chunk.text
      if !usesExplicitContext, let requiredNumber, !numberTokens(searchable).contains(requiredNumber) { continue }
      if !usesExplicitContext && !latinWords.isEmpty && latinWords.isDisjoint(with: wordTokens(searchable)) { continue }
      let counts = countedGrams(chunk.text)
      let bodyScore = terms.reduce(0) { $0 + counts[$1, default: 0] }
      if chunk.photo != nil, bodyScore == 0, selectedTarget == nil { continue }
      let titleGrams = titleTerms[chunk.title] ?? grams(chunk.title)
      titleTerms[chunk.title] = titleGrams
      let titleScore = titleGrams.intersection(terms).count
      let lexical = bodyScore * 2 + titleScore
      ranked.append((index, chunk, lexical,
                     boost(for: chunk, knowledgeBoosts: knowledgeBoosts, now: now),
                     Set(counts.keys).union(titleGrams).intersection(terms)))
    }
    // The lexical match remains the decision; freshness, a page/time location
    // and knowledge support only order candidates the text scored equally.
    ranked.sort { left, right in
      if left.lexical != right.lexical { return left.lexical > right.lexical }
      if left.boost != right.boost { return left.boost > right.boost }
      return left.index < right.index
    }
    let matched = ranked.filter { $0.lexical > 0 }
    // Keep contextual follow-ups working, but an unrelated standalone question
    // must not receive arbitrary recent sources just because they exist.
    // Weak shared terms (e.g. "担当" or "確認") should not attach whole
    // unrelated documents to a much stronger topical match. This is a lexical
    // confidence gate, not a proof that the retained evidence answers the query.
    let minimumScore = max(1, Int(ceil(Double(matched.first?.lexical ?? 0) * 2 / 3)))
    var coveredTerms = Set<String>()
    let candidates = matched.isEmpty ? (usesExplicitContext ? ranked : []) :
      matched.filter { candidate in
        let include = candidate.lexical >= minimumScore || (asksMultipleTopics && !candidate.terms.subtracting(coveredTerms).isEmpty)
        if include { coveredTerms.formUnion(candidate.terms) }
        return include
      }
    var text = ""
    var used: [ProjectCitation] = []
    var perSource: [ProjectCitation.Target: Int] = [:]
    var usedPhotos = Set<ProjectCitation.Photo>()
    for (_, chunk, _, _, _) in candidates {
      guard used.count < 8, perSource[chunk.target, default: 0] < 2 else { continue }
      if marker == .photo {
        guard let photo = chunk.photo, !usedPhotos.contains(photo) else { continue }
      }
      let safeTime = chunk.time.flatMap { $0.isFinite && $0 >= 0 && $0 < Double(Int.max) ? $0 : nil }
      let location = chunk.photo != nil ? " · 写真の文字" : chunk.page.map { " · ページ\($0)" }
        ?? safeTime.map { " · \(chunk.recordedAt == nil ? "" : "録音内 ")\(Int($0))秒" } ?? ""
      var citation = ProjectCitation(target: chunk.target, title: chunk.title, excerpt: "",
        page: chunk.page, time: chunk.time, recordedAt: chunk.recordedAt, photo: chunk.photo)
      let date = citation.recordDateLabel.map { " · \($0)" } ?? ""
      let prefix = "【\(marker.rawValue)\(used.count + 1)】 \(chunk.title.prefix(80))\(date)\(location)\n"
      let remaining = characterBudget - text.count - prefix.count - 2
      guard remaining >= 30 else { continue }
      citation.excerpt = String(chunk.text.prefix(min(700, remaining)))
      text += prefix + citation.excerpt + "\n\n"
      used.append(citation)
      if let photo = citation.photo { usedPhotos.insert(photo) }
      perSource[chunk.target, default: 0] += 1
    }
    return Context(text: text, used: used, matchedCount: matched.count)
  }

  /// A small ordering hint, never a lexical score. Freshness decays over a
  /// year, a page/time/photo location marks extractable evidence, and a subject
  /// the folder's knowledge supports adds the largest share. The lexical score
  /// always decides first.
  static func boost(for chunk: ProjectEvidenceChunk,
                    knowledgeBoosts: [ProjectCitation.Target: Double],
                    now: Date) -> Double {
    let freshness: Double
    if let recordedAt = chunk.recordedAt {
      let days = max(0, now.timeIntervalSince(recordedAt) / 86_400)
      freshness = max(0, min(1, 1 - days / 365))
    } else {
      freshness = 0
    }
    let hasLocation = chunk.page != nil || chunk.time != nil || chunk.photo != nil
    let support = max(0, min(1, knowledgeBoosts[chunk.target] ?? 0))
    return freshness * 0.6 + (hasLocation ? 0.25 : 0) + support * 0.75
  }

  private static let recordingDayExpression = try? NSRegularExpression(
    pattern: #"^\s*(?:記録日|会議日|録音日)\s*[:：が]?\s*([0-9]{4})[年/-]([0-9]{1,2})[月/-]([0-9]{1,2})(?:日)?(?:の|\s|$)"#)
  private static let calendarDateExpression = try? NSRegularExpression(
    pattern: #"[0-9]{4}[年/-][0-9]{1,2}[月/-][0-9]{1,2}"#)

  /// Dates mentioned as deadlines or as part of a comparison stay in the
  /// topical query. Only an explicit record-day qualifier narrows the scope.
  static func recordingDateQuery(_ question: String) -> (interval: DateInterval, topic: String)? {
    let normalized = question.folding(options: .widthInsensitive, locale: Locale(identifier: "ja_JP"))
    guard let match = recordingDayExpression?.firstMatch(in: normalized,
      range: NSRange(normalized.startIndex..., in: normalized)),
      let prefix = Range(match.range, in: normalized) else { return nil }
    let topic = normalized[prefix.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
    guard calendarDateExpression?.firstMatch(in: topic, range: NSRange(topic.startIndex..., in: topic)) == nil else { return nil }
    let parts = (1...3).compactMap { index in
      Range(match.range(at: index), in: normalized).flatMap { Int(normalized[$0]) }
    }
    guard parts.count == 3, parts[0] > 0 else { return nil }
    let calendar = Calendar(identifier: .gregorian)
    let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
    guard let date = calendar.date(from: components),
          let interval = calendar.dateInterval(of: .day, for: date) else { return nil }
    let resolved = calendar.dateComponents([.year, .month, .day], from: date)
    guard resolved.year == components.year, resolved.month == components.month, resolved.day == components.day else { return nil }
    return (interval, topic)
  }

  static func cited(_ answer: String, from sent: [ProjectCitation]) -> [ProjectCitation] {
    guard let expression = try? NSRegularExpression(pattern: "【資料([0-9]+)】") else { return [] }
    let range = NSRange(answer.startIndex..., in: answer)
    var indices = Set<Int>()
    for match in expression.matches(in: answer, range: range) {
      if let range = Range(match.range(at: 1), in: answer), let number = Int(answer[range]), sent.indices.contains(number - 1) {
        indices.insert(number - 1)
      }
    }
    return indices.sorted().map { sent[$0] }
  }

  static func grams(_ value: String) -> Set<String> {
    let characters = Array(value.lowercased().filter { $0.isLetter || $0.isNumber })
    guard characters.count >= 2 else { return Set(characters.map(String.init)) }
    return Set((0..<(characters.count - 1)).map { String(characters[$0...($0 + 1)]) })
  }

  static func queryGrams(_ value: String) -> Set<String> {
    var result = informativeGrams(value)
    // A name written entirely in hiragana still needs its own search terms.
    if result.isEmpty { result = grams(value) }
    let query = value.lowercased()
    let alternatives = [
      ["期限", "納期", "締切", "締め切り"], ["予算", "費用", "見積", "支出"],
      ["公開", "リリース"], ["未決", "未解決", "未承認", "保留"], ["録音", "収録"]
    ]
    for group in alternatives where group.contains(where: { query.contains($0) }) {
      for term in group { result.formUnion(informativeGrams(term)) }
    }
    return result
  }

  private static func informativeGrams(_ value: String) -> Set<String> {
    grams(value).filter { gram in
      gram.unicodeScalars.contains { !(0x3040...0x309f).contains($0.value) }
    }
  }

  private static let numberExpression = try? NSRegularExpression(pattern: #"(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(?:\.[0-9]+)?"#)

  private static func numberTokens(_ value: String) -> Set<String> {
    let normalized = value.folding(options: .widthInsensitive, locale: Locale(identifier: "en_US_POSIX"))
    guard let expression = numberExpression else { return [] }
    return Set(expression.matches(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)).compactMap {
      Range($0.range, in: normalized).map { String(normalized[$0]).replacingOccurrences(of: ",", with: "") }
    })
  }

  private static func wordTokens(_ value: String) -> Set<String> {
    Set(value.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "_" }
      .filter { $0.count >= 3 && $0.allSatisfy(\.isASCII) }.map(String.init))
  }

  private static func countedGrams(_ value: String) -> [String: Int] {
    let characters = Array(value.lowercased().filter { $0.isLetter || $0.isNumber })
    guard characters.count >= 2 else { return Dictionary(characters.map { (String($0), 1) }, uniquingKeysWith: max) }
    var counts: [String: Int] = [:]
    for index in 0..<(characters.count - 1) {
      let gram = String(characters[index...index + 1])
      counts[gram] = min(2, counts[gram, default: 0] + 1)
    }
    return counts
  }

  static func allowsContextFallback(_ value: String) -> Bool {
    let question = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if question.isEmpty { return true }
    if ["このフォルダ", "フォルダ全体", "このプロジェクト", "プロジェクト全体", "全体"].contains(where: { question.hasPrefix($0) }),
       ["要約", "まとめ", "概要", "進捗", "状況", "一覧"].contains(where: { question.contains($0) }) { return true }
    return ["短く", "もっと短く", "もう少し", "詳しく", "それ", "これ", "続け", "同じ", "要約して", "まとめて", "箇条書き", "英語に", "日本語に", "もう一度", "shorten", "make it shorter", "continue", "more detail", "summarize", "translate"].contains { question.hasPrefix($0) }
  }
}
