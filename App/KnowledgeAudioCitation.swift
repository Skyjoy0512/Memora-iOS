import Foundation

/// Resolves a knowledge citation to a playable position in the original
/// recording. A stored time is never trusted on its own: a named segment must
/// still exist, the quote must still occur in it, and the recording must still
/// have audio. When any of that fails, the citation stays text only.
enum KnowledgeAudioCitation {
  static func time(segmentID: UUID?, segment: TranscriptSegment?, quote: String,
                   storedStart: TimeInterval?, hasAudio: Bool,
                   duration: TimeInterval) -> TimeInterval? {
    guard hasAudio else { return nil }
    if segmentID != nil {
      guard let segment,
            KnowledgeEvidenceRule.excerptOccurs(quote, in: segment.text),
            let start = ProjectCitationLocation.playbackTime(segment.timestamp),
            start <= duration + 0.5 else { return nil }
      return start
    }
    guard let start = ProjectCitationLocation.playbackTime(storedStart),
          start <= duration + 0.5 else { return nil }
    return start
  }
}
