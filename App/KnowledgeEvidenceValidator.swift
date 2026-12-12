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
      guard let original = meeting(evidence.sourceID) else { return false }
      return Self.validateMeeting(
        evidence, duration: original.duration,
        searchableText: original.searchableKnowledgeText,
        segment: { id in
          original.transcript.first { $0.id == id }.map { segment in
            MeetingKnowledgeSource.Segment(
              id: segment.id, speaker: segment.speaker, speakerID: segment.speakerID,
              timestamp: segment.timestamp, endTime: segment.endTime, text: segment.text)
          }
        })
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

  /// The same meeting check against a value that can be read off the main
  /// actor. `normalizedSearchableText` is the record's text normalised once.
  func validate(_ evidence: KnowledgeEvidence, revision: String?,
                in source: MeetingKnowledgeSource,
                normalizedSearchableText: String) -> Bool {
    guard evidence.isWellFormed, evidence.sourceType == .meeting,
          evidence.sourceID == source.id else { return false }
    if let revision, evidence.sourceRevision != revision { return false }
    return Self.validateMeeting(
      evidence, duration: source.duration,
      normalizedSearchableText: normalizedSearchableText,
      segment: { id in source.segment(id) })
  }

  private static func validateMeeting(
    _ evidence: KnowledgeEvidence, duration: TimeInterval,
    searchableText: String,
    segment: (UUID) -> MeetingKnowledgeSource.Segment?
  ) -> Bool {
    validateMeeting(evidence, duration: duration,
                    normalizedSearchableText: KnowledgeEvidenceRule.normalized(searchableText),
                    segment: segment)
  }

  private static func validateMeeting(
    _ evidence: KnowledgeEvidence, duration: TimeInterval,
    normalizedSearchableText: String,
    segment: (UUID) -> MeetingKnowledgeSource.Segment?
  ) -> Bool {
    if let segmentID = evidence.transcriptSegmentID {
      guard let segment = segment(segmentID),
            KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, in: segment.text),
            KnowledgeEvidenceRule.timeRangeIsValid(
              start: evidence.audioStartTime, end: evidence.audioEndTime,
              segmentStart: segment.timestamp, segmentEnd: segment.endTime,
              duration: duration) else { return false }
      return evidence.page == nil
    }
    guard KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, inNormalized: normalizedSearchableText),
          evidence.page == nil else { return false }
    return KnowledgeEvidenceRule.timeRangeIsValid(
      start: evidence.audioStartTime, end: evidence.audioEndTime,
      segmentStart: nil, segmentEnd: nil, duration: duration)
  }

  /// A source's evidence is checked against the passages that were read, not
  /// only against its fingerprint: the quote must occur on the page it names.
  func validate(_ evidence: KnowledgeEvidence, revision: String?,
                source: ProjectSource, blocks: [ProjectSourceText]) -> Bool {
    guard evidence.isWellFormed, evidence.sourceType == .source,
          evidence.sourceID == source.id,
          evidence.transcriptSegmentID == nil,
          evidence.audioStartTime == nil, evidence.audioEndTime == nil,
          source.canProvideText || source.summary?.isEmpty == false,
          KnowledgeEvidenceRule.pageIsValid(evidence.page, pageCount: source.pageCount) else {
      return false
    }
    if let revision, evidence.sourceRevision != revision { return false }
    if let fingerprint = evidence.sourceFingerprint, fingerprint != source.contentFingerprint {
      return false
    }
    let pages = blocks.filter { evidence.page == nil || $0.page == evidence.page }
    return pages.contains { KnowledgeEvidenceRule.excerptOccurs(evidence.excerpt, in: $0.text) }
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
