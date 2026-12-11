import Foundation

/// Resolves evidence against the originals that are actually stored. Nothing a
/// model returned is trusted until the source, the segment, the text, the time
/// and the page all resolve here.
struct KnowledgeEvidenceValidator {
  var meeting: (UUID) -> Meeting?
  var source: (UUID) -> ProjectSource?
  var document: (UUID) -> MemoraDocument?

  init(meeting: @escaping (UUID) -> Meeting?, source: @escaping (UUID) -> ProjectSource?,
       document: @escaping (UUID) -> MemoraDocument?) {
    self.meeting = meeting
    self.source = source
    self.document = document
  }

  /// `revision` is the revision the extraction consumed. Evidence that names a
  /// different revision belongs to an older read and must not be stored as
  /// support for the current one.
  func validate(_ evidence: KnowledgeEvidence, revision: String? = nil) -> Bool {
    guard evidence.isWellFormed else { return false }
    if let revision, evidence.sourceRevision != revision { return false }
    switch evidence.sourceType {
    case .meeting:
      return validateMeeting(evidence)
    case .source:
      return validateSource(evidence)
    case .document:
      return validateDocument(evidence)
    case .task, .person:
      // Tasks and people are not sources of their own; a claim about them is
      // evidenced by the meeting or source that said it.
      return false
    }
  }

  private func validateMeeting(_ evidence: KnowledgeEvidence) -> Bool {
    guard let meeting = meeting(evidence.sourceID) else { return false }
    if let segmentID = evidence.transcriptSegmentID {
      guard let segment = meeting.transcript.first(where: { $0.id == segmentID }),
            KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, in: segment.text),
            KnowledgeEvidenceRule.timeRangeIsValid(
              start: evidence.audioStartTime, end: evidence.audioEndTime,
              segmentStart: segment.timestamp, segmentEnd: segment.endTime,
              duration: meeting.duration) else { return false }
      return evidence.page == nil
    }
    let original = [meeting.summary, meeting.notes]
      + meeting.decisions + meeting.openQuestions + meeting.keyPoints
      + meeting.transcript.map(\.text)
    guard KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, in: original.joined(separator: "\n")) else {
      return false
    }
    guard evidence.page == nil else { return false }
    return KnowledgeEvidenceRule.timeRangeIsValid(
      start: evidence.audioStartTime, end: evidence.audioEndTime,
      segmentStart: nil, segmentEnd: nil, duration: meeting.duration)
  }

  private func validateSource(_ evidence: KnowledgeEvidence) -> Bool {
    guard let source = source(evidence.sourceID),
          source.canProvideText || source.summary?.isEmpty == false,
          evidence.transcriptSegmentID == nil,
          KnowledgeEvidenceRule.pageIsValid(evidence.page, pageCount: source.pageCount) else { return false }
    // The excerpt itself is checked while the extracted text is in hand; here
    // the fingerprint proves the text did not change since.
    if let fingerprint = evidence.sourceFingerprint, fingerprint != source.contentFingerprint {
      return false
    }
    return evidence.audioStartTime == nil && evidence.audioEndTime == nil
  }

  private func validateDocument(_ evidence: KnowledgeEvidence) -> Bool {
    guard let document = document(evidence.sourceID),
          evidence.transcriptSegmentID == nil,
          evidence.page == nil else { return false }
    let original = document.markdown + "\n" + document.slides.map { slide in
      ([slide.title] + slide.bullets + [slide.notes]).joined(separator: "\n")
    }.joined(separator: "\n")
    return KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, in: original)
  }
}
