import Foundation

/// Level 2 must add meaning without adding invented support. Every claim it
/// produces is checked against the record; a missing segment, a paraphrased
/// quote, an unknown person or an unknown kind is dropped rather than repaired.
@main
struct KnowledgeLevel2Checks {
  static func main() {
    let source = MeetingKnowledgeSource(meeting: fixture())
    let input = KnowledgeLevel2Extractor.Input(
      source: source, revision: "r1",
      knownValues: ["予算は500万円で承認"],
      participants: [personID: "田中"])

    checkValidClaim(source: source, input: input)
    checkEvidenceRules(source: source, input: input)
    checkPeopleAndKinds(input: input)
    checkStatusIsNotDecidedByModel(input: input)
    checkDuplicatesAndBounds(source: source, input: input)
    checkMalformedDocuments()
    checkPromptIsBounded(source: source, input: input)
    print("KnowledgeLevel2Checks: passed (traceable claims only, quotes checked, people and kinds limited, model cannot confirm, duplicates dropped, malformed JSON ignored, bounded prompt)")
  }

  static let personID = UUID()
  static let segmentID = UUID()

  static func fixture() -> Meeting {
    let segment = TranscriptSegment(
      id: segmentID, speaker: "田中", speakerID: nil, timestamp: 12,
      endTime: 20, text: "来月のリリースは1月10日に変更します。理由は認証の見直しです。")
    let second = TranscriptSegment(
      id: UUID(), speaker: "佐藤", speakerID: nil, timestamp: 30,
      endTime: 38, text: "予算は500万円で承認しました。")
    return Meeting(
      id: UUID(), createdAt: Date(timeIntervalSince1970: 1_800_000_000), duration: 120,
      summary: "リリース日を1月10日に変更した。予算は500万円で承認。",
      notes: "", decisions: [], openQuestions: [], keyPoints: [],
      transcript: [segment, second], participantIDs: [personID],
      summaryVersions: [], activeSummaryVersionID: nil)
  }

  static func claim(_ kind: String = "decision", subject: String = "リリース日",
                    value: String = "リリースは1月10日に変更",
                    quote: String? = "来月のリリースは1月10日に変更します。",
                    segmentID: String? = nil, page: Int? = nil,
                    people: [String]? = nil, status: String? = "active",
                    change: KnowledgeClaimChange? = nil) -> KnowledgeClaim {
    KnowledgeClaim(kind: kind, subject: subject, value: value, status: status,
                   quote: quote, segmentID: segmentID ?? Self.segmentID.uuidString,
                   page: page, relatedPersonIDs: people, change: change, confidence: 0.9)
  }

  static func candidates(_ claims: [KnowledgeClaim], input: KnowledgeLevel2Extractor.Input) -> [KnowledgeCandidate] {
    KnowledgeLevel2Extractor.candidates(from: KnowledgeClaimDocument(claims: claims), input: input)
  }

  static func checkValidClaim(source: MeetingKnowledgeSource, input: KnowledgeLevel2Extractor.Input) {
    let result = candidates([claim(people: [personID.uuidString])], input: input)
    precondition(result.count == 1)
    let candidate = result[0]
    precondition(candidate.kind == .decision)
    precondition(candidate.value == "リリースは1月10日に変更")
    precondition(candidate.subjectKey.hasPrefix("l2:decision:"), "the model chose the identity")
    precondition(candidate.evidence.count == 1)
    precondition(candidate.evidence[0].transcriptSegmentID == segmentID)
    precondition(candidate.evidence[0].audioStartTime == 12)
    precondition(candidate.evidence[0].sourceRevision == "r1")
    precondition(candidate.relatedPersonIDs == [personID])
    precondition(candidate.origin == .transcriptExtraction)
    precondition(candidate.effectiveAt == source.createdAt)
  }

  static func checkEvidenceRules(source: MeetingKnowledgeSource, input: KnowledgeLevel2Extractor.Input) {
    // A quote that is not in the named segment falls back to the record only
    // when it occurs there; a paraphrase is refused everywhere.
    let wrongSegment = candidates([claim(segmentID: UUID().uuidString)], input: input)
    precondition(wrongSegment.count == 1, "a real quote in the record was refused")
    precondition(wrongSegment[0].evidence[0].transcriptSegmentID == nil)

    let paraphrase = candidates([claim(quote: "リリースを1月10日まで延期する方針")], input: input)
    precondition(paraphrase.isEmpty, "a paraphrase became evidence")

    let invented = candidates([claim(quote: "クラウド費用は月20万円")], input: input)
    precondition(invented.isEmpty, "an invented quote became evidence")

    // A page belongs to a paged original, not to a meeting.
    let paged = candidates([claim(page: 3)], input: input)
    precondition(paged.isEmpty, "a meeting claim carried a PDF page")

    // A short quote is refused because it matches almost anything.
    let short = candidates([claim(quote: "1月")], input: input)
    precondition(short.isEmpty, "a two-character quote was accepted")
  }

  static func checkPeopleAndKinds(input: KnowledgeLevel2Extractor.Input) {
    let unknownPerson = candidates([claim(people: [UUID().uuidString])], input: input)
    precondition(unknownPerson.count == 1 && unknownPerson[0].relatedPersonIDs.isEmpty,
                 "an unknown person was attached")

    let unknownKind = candidates([claim("opinion")], input: input)
    precondition(unknownKind.isEmpty, "an unknown kind was stored")

    let action = candidates([claim("action")], input: input)
    precondition(action.first?.kind == .commitment, "an action was not kept as a commitment")

    let emptySubject = candidates([claim(subject: " ") ], input: input)
    precondition(emptySubject.isEmpty)
  }

  static func checkStatusIsNotDecidedByModel(input: KnowledgeLevel2Extractor.Input) {
    let resolved = candidates([claim(status: "resolved")], input: input)
    precondition(resolved.count == 1)
    precondition(resolved[0].status == .active, "the model claimed a decision was final")
    precondition(resolved[0].status != .resolved)

    let proposed = candidates([claim(status: "proposed")], input: input)
    precondition(proposed[0].status == .proposed)

    let question = candidates([claim("openQuestion", subject: "認証方式",
                                     value: "認証方式をどうするか", status: "resolved")], input: input)
    precondition(question.count == 1 && question[0].status == .unresolved,
                 "the model closed an open question without the reconciler")
  }

  static func checkDuplicatesAndBounds(source: MeetingKnowledgeSource, input: KnowledgeLevel2Extractor.Input) {
    let duplicate = candidates([claim(subject: "予算", value: "予算は500万円で承認",
                                      quote: "予算は500万円で承認しました。",
                                      segmentID: UUID().uuidString)],
                               input: input)
    precondition(duplicate.isEmpty, "a local value was extracted twice")

    let same = claim()
    let twice = candidates([same, same], input: input)
    precondition(twice.count == 1, "a duplicate claim was stored twice")

    var longClaims: [KnowledgeClaim] = []
    for index in 0..<80 {
      longClaims.append(claim(subject: "話題\(index)",
                              value: "検討事項その\(index)について確認した",
                              quote: "来月のリリースは1月10日に変更します。"))
    }
    let bounded = candidates(longClaims, input: input)
    precondition(bounded.count <= KnowledgeLevel2Extractor.maximumClaims,
                 "the claim count was not bounded")
  }

  static func checkMalformedDocuments() {
    precondition(KnowledgeClaimParser.parse("") == nil)
    precondition(KnowledgeClaimParser.parse("{\"claims\": [{\"kind\": 1}]}") == nil)
    precondition(KnowledgeClaimParser.parse("説明だけ") == nil)
    let fenced = """
    ```json
    {"claims":[{"kind":"decision","subject":"予算","value":"予算は500万円で承認","quote":"予算は500万円で承認しました。"}]}
    ```
    """
    precondition(KnowledgeClaimParser.parse(fenced)?.claims.count == 1)
    // Unknown keys are ignored, including a model-supplied identity.
    let withKey = #"{"claims":[{"kind":"fact","subject":"予算","value":"予算は500万円","quote":"予算は500万円で承認しました。","subjectKey":"topic:予算"}]}"#
    let parsed = KnowledgeClaimParser.parse(withKey)
    precondition(parsed?.claims.count == 1)
    precondition(parsed?.claims[0].subject == "予算")
  }

  static func checkPromptIsBounded(source: MeetingKnowledgeSource, input: KnowledgeLevel2Extractor.Input) {
    let prompt = KnowledgeLevel2Extractor.prompt(for: input)
    precondition(!prompt.system.isEmpty && !prompt.user.isEmpty)
    precondition(prompt.system.contains("quote"))
    precondition(prompt.user.contains("田中"), "participant names were not offered")
    precondition(prompt.user.contains(source.transcript[0].id.uuidString),
                 "the segment ids were not offered")
    // A short record is not worth a semantic pass.
    var short = fixture()
    short.transcript = []
    precondition(!KnowledgeLevel2Extractor.canRun(on: MeetingKnowledgeSource(meeting: short)))
  }
}
