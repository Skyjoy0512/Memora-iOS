import Foundation

/// The semantic half of knowledge extraction. The local pass reads the lists a
/// summary already holds; this pass reads what they cannot: the subject behind a
/// differently worded sentence, a value that changed, an answer that closes an
/// old question, and the reason a decision moved. Every claim it produces goes
/// through the same evidence validator as the local pass, and a claim with no
/// traceable quote is dropped.
enum KnowledgeLevel2Extractor {
  static let maximumClaims = 40
  static let maximumInputCharacters = 24_000
  static let minimumTranscriptCharacters = 400
  static let maximumOutputTokens = 4_000

  struct Input: Sendable {
    var source: MeetingKnowledgeSource
    var revision: String
    /// Values the local pass already produced, so the model is asked for what
    /// is missing rather than for a second copy.
    var knownValues: [String]
    /// Names and identifiers a person may be attributed to.
    var participants: [UUID: String]
  }

  static func canRun(on source: MeetingKnowledgeSource) -> Bool {
    source.transcript.reduce(0) { $0 + $1.text.count } >= minimumTranscriptCharacters
  }

  /// The whole request, built once so a test can inspect exactly what the model
  /// is told and what it is forbidden to invent.
  static func prompt(for input: Input) -> (system: String, user: String) {
    let system = """
    あなたは会議記録から知識を抽出する工程です。与えられた記録に書かれていることだけを扱います。
    次のJSONだけを出力し、前後に説明を付けません。
    {"claims":[{"kind":"decision|openQuestion|fact|risk|requirement|constraint|issue|commitment|proposal","subject":"話題を表す短い名詞","value":"記録に基づく主張","status":"active|proposed|unresolved","quote":"原文からの逐語引用","segmentID":"与えられたIDのみ","related_person_ids":["与えられたIDのみ"],"change":{"relation":"supersedes|contradicts|resolves","previous_value":"以前の値","reason":"変更理由"},"confidence":0.0}]}

    規則:
    - quote は原文の連続した文をそのまま写します。要約や言い換えは禁止です。
    - segmentID は与えられた一覧にあるものだけを使います。推測したIDは禁止です。
    - 人物は related_person_ids に与えられたIDだけを使います。
    - 同じ話題の値を言い換えただけの claim は出しません。
    - 現在の値を推測で上書きしません。変わったときは change.relation に supersedes を入れ、reason に記録から読める理由を書きます。
    - 未解決の問いが今回の発言で答えられたときは、その問いを kind=openQuestion で繰り返さず、change.relation=resolves を持つ claim にします。
    - 記録に無い一般知識や推測は出しません。確信が持てないものは出しません。
    """
    var known = input.knownValues.prefix(40).map { "- " + $0 }.joined(separator: "\n")
    if known.isEmpty { known = "（なし）" }
    let people = input.participants.isEmpty
      ? "（なし）"
      : input.participants.map { "\($0.key.uuidString): \($0.value)" }.sorted().joined(separator: "\n")
    let transcript = transcriptWindow(input.source)
    let user = """
    # 記録
    \(transcript)

    # 要約
    \(bounded(input.source.summary, limit: 4_000))

    # すでに抽出済みの値（同じ内容は出さない）
    \(known)

    # 人物ID
    \(people)

    この記録から読み取れる知識をJSONで返してください。
    """
    return (system, user)
  }

  /// A long recording keeps its opening and its end: the opening states the
  /// topic, the end holds the decisions and the answers.
  static func transcriptWindow(_ source: MeetingKnowledgeSource) -> String {
    let lines = source.transcript.map { segment -> String in
      var line = "[\(segment.id.uuidString)] \(segment.speaker): \(segment.text)"
      line += " (\(Int(segment.timestamp))s)"
      return line
    }
    var text = lines.joined(separator: "\n")
    guard text.count > maximumInputCharacters else { return text }
    let half = maximumInputCharacters / 2
    let head = String(text.prefix(half))
    let tail = String(text.suffix(half))
    // Avoid splitting a line in a way that drops the segment id of the tail.
    if let newline = tail.firstIndex(of: "\n"), tail.distance(from: tail.startIndex, to: newline) < 200 {
      text = head + "\n…\n" + String(tail[tail.index(after: newline)...])
    } else {
      text = head + "\n…\n" + tail
    }
    return text
  }

  private static func bounded(_ text: String, limit: Int) -> String {
    guard text.count > limit else { return text }
    return String(text.prefix(limit)) + "…"
  }

  /// Turns parsed claims into candidates bound to real evidence. A claim whose
  /// quote, segment or person does not resolve is dropped here; the caller
  /// validates the survivors once more before storage.
  static func candidates(from document: KnowledgeClaimDocument, input: Input,
                         now: Date = .now) -> [KnowledgeCandidate] {
    var result: [KnowledgeCandidate] = []
    var seen: Set<String> = []
    let known = Set(input.knownValues.map {
      KnowledgeEvidenceRule.normalized($0).lowercased()
    })
    let searchable = KnowledgeEvidenceRule.normalized(input.source.searchableText)

    for claim in document.claims {
      guard result.count < maximumClaims,
            let kind = kind(for: claim.kind) else { continue }
      let subject = claim.subject.trimmingCharacters(in: .whitespacesAndNewlines)
      let value = claim.value.trimmingCharacters(in: .whitespacesAndNewlines)
      guard subject.count >= 2, subject.count <= KnowledgeItem.maximumSubjectLength,
            value.count >= 4, value.count <= KnowledgeItem.maximumValueLength else { continue }
      let normalized = KnowledgeEvidenceRule.normalized(value).lowercased()
      // A paraphrase of a value the local pass already produced adds nothing.
      guard !known.contains(normalized) else { continue }
      let key = kind.rawValue + "\u{1F}" + subject + "\u{1F}" + normalized
      guard seen.insert(key).inserted else { continue }

      let evidence = evidence(for: claim, input: input, searchable: searchable)
      guard !evidence.isEmpty else { continue }

      let people = (claim.relatedPersonIDs ?? []).compactMap(UUID.init(uuidString:))
        .filter { input.participants[$0] != nil }
      let change = claim.change.flatMap { change -> KnowledgeCandidate.Change? in
        guard let relation = change.relation.flatMap(KnowledgeChangeRelation.init(rawValue:)) else {
          return nil
        }
        let reason = change.reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        return KnowledgeCandidate.Change(
          relation: relation,
          reason: reason?.isEmpty == false ? String(reason!.prefix(500)) : nil)
      }
      result.append(KnowledgeCandidate(
        kind: kind,
        subjectKey: "l2:" + kind.rawValue + ":" + KnowledgeSubjectKey.normalized(subject),
        subject: subject,
        value: value,
        status: status(for: claim, kind: kind),
        origin: .transcriptExtraction,
        effectiveAt: input.source.createdAt,
        evidence: evidence,
        relatedPersonIDs: people,
        change: change))
    }
    return result
  }

  private static func evidence(for claim: KnowledgeClaim, input: Input,
                               searchable: String) -> [KnowledgeEvidence] {
    let quote = (claim.quote ?? claim.value).trimmingCharacters(in: .whitespacesAndNewlines)
    guard quote.count >= 4 else { return [] }
    if let id = claim.segmentID.flatMap(UUID.init(uuidString:)),
       claim.page == nil,
       let segment = input.source.segment(id),
       KnowledgeEvidenceRule.excerptOccurs(quote, in: segment.text) {
      return [KnowledgeEvidence(
        sourceType: .meeting, sourceID: input.source.id,
        transcriptSegmentID: segment.id,
        audioStartTime: max(0, segment.timestamp),
        audioEndTime: segment.endTime.map { min($0, input.source.duration) },
        excerpt: String(quote.prefix(1_000)),
        sourceFingerprint: input.revision, sourceRevision: input.revision,
        recordedAt: input.source.createdAt,
        extractionVersion: KnowledgeLayer.extractionVersion)]
    }
    // A page only makes sense for a paged original; this pass reads a meeting.
    guard claim.page == nil,
          KnowledgeEvidenceRule.excerptOccurs(quote, inNormalized: searchable) else { return [] }
    return [KnowledgeEvidence(
      sourceType: .meeting, sourceID: input.source.id,
      excerpt: String(quote.prefix(1_000)),
      sourceFingerprint: input.revision, sourceRevision: input.revision,
      recordedAt: input.source.createdAt,
      extractionVersion: KnowledgeLayer.extractionVersion)]
  }

  private static func kind(for raw: String) -> KnowledgeKind? {
    switch raw.trimmingCharacters(in: .whitespacesAndNewlines) {
    case "decision", "agreement": .decision
    case "openQuestion", "open_question", "question": .openQuestion
    case "fact", "keyFact", "key_fact", "number", "date": .fact
    case "risk": .risk
    case "requirement": .requirement
    case "constraint", "dependency": .constraint
    case "issue": .issue
    case "commitment", "action": .commitment
    case "proposal", "alternative": .proposal
    default: nil
    }
  }

  /// A model may propose a state, but it may not claim that an old question was
  /// answered or that a value is final. Resolution happens in the reconciler,
  /// which needs the question and the answer in the same transaction.
  private static func status(for claim: KnowledgeClaim, kind: KnowledgeKind) -> KnowledgeStatus {
    switch claim.status?.trimmingCharacters(in: .whitespacesAndNewlines) {
    case "active": return .active
    case "proposed": return kind == .proposal || kind == .decision ? .proposed : .active
    case "unresolved": return kind.tracksOpenState ? .unresolved : .active
    case "disputed", "uncertain": return .disputed
    default: return kind == .openQuestion ? .unresolved : (kind == .proposal ? .proposed : .active)
    }
  }
}
