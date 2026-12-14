import Foundation

@main
struct SummaryParserToleranceChecks {
  static func main() {
    let strings = reply("""
    {"templateID":"content.adaptive","keyPoints":["A"],"decisions":["Decide A"],"openQuestions":["Question A"],"actions":[{"title":"Do A","detail":"D","owner":null,"due":null}],"sourceReferences":[],"knowledge":{"schemaVersion":1,"selectedProfileIDs":[],"contentType":"unknown","topics":[],"facts":[],"coverage":[]}}
    """)
    let stringResult = SummaryResponseParser.parse(strings)
    precondition(stringResult.hasCompleteExtraction)
    precondition(stringResult.decisions == ["Decide A"])
    precondition(stringResult.openQuestions == ["Question A"])

    let objects = reply("""
    {"templateID":"content.adaptive","keyPoints":[{"text":"A"}],"decisions":[{"title":"Decide A","detail":"Because A"}],"openQuestions":[{"question":"Question A"}],"actions":[{"title":"Do A","detail":"D","owner":null,"due":null}],"sourceReferences":[],"knowledge":{"schemaVersion":1,"selectedProfileIDs":[],"contentType":"unknown","topics":[],"facts":[],"coverage":[]}}
    """)
    let objectResult = SummaryResponseParser.parse(objects)
    precondition(objectResult.hasCompleteExtraction)
    precondition(objectResult.keyPoints == ["A"])
    precondition(objectResult.decisions == ["Decide A"])
    precondition(objectResult.openQuestions == ["Question A"])

    let malformed = reply("""
    {"templateID":"content.adaptive","decisions":[{"detail":"Only detail"},{"title":"Keep me"},{}],"openQuestions":[],"actions":[],"knowledge":null}
    """)
    let malformedResult = SummaryResponseParser.parse(malformed)
    precondition(malformedResult.hasCompleteExtraction)
    precondition(malformedResult.decisions == ["Only detail", "Keep me"])

    let invalid = "# Summary\n\n<memora-data>\n{not json}\n</memora-data>"
    precondition(!SummaryResponseParser.parse(invalid).hasCompleteExtraction)
    print("SummaryParserToleranceChecks: passed (string and object decisions/questions, malformed element isolation, invalid JSON refusal)")
  }

  static func reply(_ json: String) -> String {
    "# Summary\n\n<memora-data>\n\(json)\n</memora-data>"
  }
}
