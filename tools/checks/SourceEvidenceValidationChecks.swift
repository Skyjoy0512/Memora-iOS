import Foundation

// The meeting stub keeps the shared validator compilable; this check only uses
// the source path.
extension Meeting {
  var searchableKnowledgeText: String { summary }
}

/// A source citation must name a page that still has the quote. A fingerprint
/// only proves the file did not change; it does not prove the quote exists.
@main
struct SourceEvidenceValidationChecks {
  static func main() {
    let sourceID = UUID()
    var source = ProjectSource(id: sourceID, kind: .pdf, title: "計画書")
    source.processingStatus = .ready
    source.extractedTextReference = "text-1"
    source.contentFingerprint = "fp-1"
    source.pageCount = 3
    let blocks = [
      ProjectSourceText(text: "リリース日は1月10日です。", page: 1),
      ProjectSourceText(text: "予算は500万円で承認しました。", page: 2)
    ]
    let validator = KnowledgeEvidenceValidator(
      meeting: { _ in nil }, source: { $0 == sourceID ? source : nil },
      document: { _ in nil })

    func evidence(page: Int?, quote: String, revision: String = "r1",
                  fingerprint: String? = "fp-1") -> KnowledgeEvidence {
      KnowledgeEvidence(sourceType: .source, sourceID: sourceID, page: page,
                        excerpt: quote, sourceFingerprint: fingerprint,
                        sourceRevision: revision,
                        extractionVersion: KnowledgeLayer.extractionVersion)
    }

    precondition(validator.validate(evidence(page: 1, quote: "リリース日は1月10日です。"),
                                    revision: "r1", source: source, blocks: blocks))
    precondition(validator.validate(evidence(page: 2, quote: "予算は500万円"),
                                    revision: "r1", source: source, blocks: blocks))
    precondition(validator.validate(evidence(page: nil, quote: "予算は500万円"),
                                    revision: "r1", source: source, blocks: blocks),
                 "a citation without a page did not search the passages")
    precondition(!validator.validate(evidence(page: 2, quote: "リリース日は1月10日です。"),
                                     revision: "r1", source: source, blocks: blocks),
                 "a quote was accepted on the wrong page")
    precondition(!validator.validate(evidence(page: 1, quote: "会場は第2会議室"),
                                     revision: "r1", source: source, blocks: blocks),
                 "a quote that is not in the passage was accepted")
    precondition(!validator.validate(evidence(page: 1, quote: "リリース日は1月10日です。",
                                              revision: "r2"),
                                     revision: "r1", source: source, blocks: blocks),
                 "an old revision was accepted")
    precondition(!validator.validate(evidence(page: 1, quote: "予算は500万円",
                                              fingerprint: "fp-old"),
                                     revision: "r1", source: source, blocks: blocks),
                 "a changed source was accepted")
    precondition(!validator.validate(evidence(page: 4, quote: "予算は500万円"),
                                     revision: "r1", source: source, blocks: blocks),
                 "a page beyond the document was accepted")
    var timed = evidence(page: 1, quote: "リリース日は1月10日です。")
    timed.audioStartTime = 3
    precondition(!validator.validate(timed, revision: "r1", source: source, blocks: blocks),
                 "a PDF citation carried an audio time")

    // A source that can only offer a summary has no passage to quote.
    var summaryOnly = source
    summaryOnly.extractedTextReference = nil
    summaryOnly.processingStatus = .unavailable
    summaryOnly.summary = "要約だけ"
    precondition(!validator.validate(evidence(page: nil, quote: "要約だけ"),
                                     revision: "r1", source: summaryOnly, blocks: blocks),
                 "a summary-only source was quoted as if it were the original")
    print("SourceEvidenceValidationChecks: passed (page and quote must resolve, fingerprint and revision checked, summary is not an original, audio time refused)")
  }
}
