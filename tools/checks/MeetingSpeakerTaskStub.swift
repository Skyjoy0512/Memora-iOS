import Foundation

// Standalone meeting checks compile the production meeting edits without the
// voice-task extension; these hooks keep the edit path linked.
struct SpeakerTaskOwnershipEvidence {}

extension MemoraModel {
  func currentSpeakerTaskEvidence(for record: Meeting) -> SpeakerTaskOwnershipEvidence? { nil }
  func keepSpeakerTaskEvidence(_ evidence: SpeakerTaskOwnershipEvidence?, in meetingID: UUID) {}
  func reconsiderTaskOwners(in meetingID: UUID) {}
  static func followSpeakerNames(before: [TranscriptSegment], in record: inout Meeting) {}
}
