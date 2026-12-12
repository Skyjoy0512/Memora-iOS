import Foundation

@main
struct KnowledgeAudioCitationChecks {
  static func main() {
    let segment = TranscriptSegment(id: UUID(), speaker: "田中", speakerIsCertain: true,
                                    timestamp: 12, text: "予算は500万円で承認しました。", endTime: 20)
    precondition(KnowledgeAudioCitation.time(
      segmentID: segment.id, segment: segment, quote: "予算は500万円", storedStart: 3,
      hasAudio: true, duration: 60) == 12, "a valid segment did not win over a stored time")
    precondition(KnowledgeAudioCitation.time(
      segmentID: segment.id, segment: segment, quote: "予算は800万円", storedStart: 3,
      hasAudio: true, duration: 60) == nil, "a changed quote kept its old position")
    precondition(KnowledgeAudioCitation.time(
      segmentID: segment.id, segment: nil, quote: "予算は500万円", storedStart: 3,
      hasAudio: true, duration: 60) == nil, "a deleted segment fell back to a stale time")
    precondition(KnowledgeAudioCitation.time(
      segmentID: nil, segment: nil, quote: "予算", storedStart: 3,
      hasAudio: false, duration: 60) == nil, "a recording without audio offered playback")
    precondition(KnowledgeAudioCitation.time(
      segmentID: nil, segment: nil, quote: "予算", storedStart: 3,
      hasAudio: true, duration: 60) == 3, "a stored time in range was refused")
    precondition(KnowledgeAudioCitation.time(
      segmentID: nil, segment: nil, quote: "予算", storedStart: 90,
      hasAudio: true, duration: 60) == nil, "a stored time beyond the recording was accepted")
    print("KnowledgeAudioCitationChecks: passed (segment wins, changed quote refused, deleted segment refused, missing audio refused, stored time bounded)")
  }
}
