import Foundation

/// The part of a record that knowledge extraction reads, copied into a value
/// that can be processed off the main actor. It holds text and times only —
/// no URL, audio or image — so moving the work away from the UI never copies
/// the recording itself.
struct MeetingKnowledgeSource: Sendable {
  struct Segment: Sendable {
    var id: UUID
    var speaker: String
    var speakerID: String?
    var timestamp: TimeInterval
    var endTime: TimeInterval?
    var text: String
  }

  var id: UUID
  var createdAt: Date
  var duration: TimeInterval
  var summary: String
  var notes: String
  var decisions: [String]
  var openQuestions: [String]
  var keyPoints: [String]
  var transcript: [Segment]
  var participantIDs: [UUID]?
  var activeSummaryKnowledge: SummaryKnowledge?

  init(meeting: Meeting) {
    id = meeting.id
    createdAt = meeting.createdAt
    duration = meeting.duration
    summary = meeting.summary
    notes = meeting.notes
    decisions = meeting.decisions
    openQuestions = meeting.openQuestions
    keyPoints = meeting.keyPoints
    transcript = meeting.transcript.sorted { $0.timestamp < $1.timestamp }.map { segment in
      Segment(id: segment.id, speaker: segment.speaker, speakerID: segment.speakerID,
              timestamp: segment.timestamp, endTime: segment.endTime, text: segment.text)
    }
    participantIDs = meeting.participantIDs
    activeSummaryKnowledge = meeting.summaryVersions
      .first(where: { $0.id == meeting.activeSummaryVersionID })?.knowledge
  }

  /// Everything extraction may quote. The title is deliberately absent: a
  /// title is not a spoken statement.
  var searchableText: String {
    ([summary, notes] + decisions + openQuestions + keyPoints + transcript.map(\.text))
      .joined(separator: "\n")
  }

  func segment(_ id: UUID) -> Segment? {
    transcript.first { $0.id == id }
  }
}
