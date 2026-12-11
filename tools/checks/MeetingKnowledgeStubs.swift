import Foundation

// The extractor reads only these fields from a record.
struct Meeting: Identifiable {
  var id: UUID
  var createdAt: Date
  var duration: TimeInterval
  var summary: String
  var notes: String
  var decisions: [String]
  var openQuestions: [String]
  var keyPoints: [String]
  var transcript: [TranscriptSegment]
  var participantIDs: [UUID]?
  var summaryVersions: [TemplateSummary] = []
  var activeSummaryVersionID: UUID?
}

struct TemplateSummary {
  var id: UUID
  var knowledge: SummaryKnowledge?
}

struct TranscriptSegment: Identifiable {
  var id: UUID
  var speaker: String
  var speakerID: String?
  var timestamp: TimeInterval
  var endTime: TimeInterval?
  var text: String
}
