import Foundation

// Person Intelligence on top of the record-only `memory(of:)`. Kept in its own
// file so the record view stays usable without the knowledge layer and the
// person fixtures that use a minimal record shape are unaffected.
extension MemoraModel {
  /// The record memory plus what the knowledge layer holds for this person.
  /// Participation and speech stay apart: a meeting they attended is not
  /// evidence that they said or agreed to its decisions.
  func personMemory(of personID: UUID) -> PersonMemory? {
    guard var memory = memory(of: personID) else { return nil }
    guard isKnowledgeLoaded, !knowledgeLoadFailed else { return memory }
    let relatedIDs = Set(memory.meetings.map(\.id))
    let normalizedName = PersonIdentity.normalized(memory.person.name)
    let uniqueName = people.filter {
      PersonIdentity.normalized($0.name) == normalizedName
    }.count == 1

    var knowledge: [PersonMemory.KnowledgeLine] = []
    var seenKnowledge: Set<UUID> = []
    for item in knowledgeItems where item.isCurrent
      && item.relatedPersonIDs.contains(personID)
      && seenKnowledge.insert(item.id).inserted {
      let evidence = knowledgeEvidence.first { row in
        item.evidenceIDs.contains(row.id) && relatedIDs.contains(row.sourceID)
      }
      knowledge.append(PersonMemory.KnowledgeLine(
        id: item.id, kindLabel: item.kind.label, subject: item.subject,
        value: item.currentValue, statusLabel: item.status.label,
        isProposal: item.status == .proposed,
        isUnresolved: item.status == .unresolved,
        date: item.effectiveAt,
        meetingID: evidence?.sourceID, audioStartTime: evidence?.audioStartTime))
      if knowledge.count >= 16 { break }
    }
    knowledge.sort { $0.date > $1.date }

    var statements: [PersonMemory.Statement] = []
    for meeting in memory.meetings.prefix(20) {
      for segment in meeting.transcript where
        segment.speakerID == personID.uuidString
        || (segment.speakerIsCertain && uniqueName
            && PersonIdentity.normalized(segment.speaker) == normalizedName) {
        statements.append(PersonMemory.Statement(
          meetingID: meeting.id, meetingTitle: meeting.displayTitle,
          date: meeting.createdAt, text: segment.text, start: segment.timestamp))
        if statements.count >= 12 { break }
      }
      if statements.count >= 12 { break }
    }

    memory.knowledge = knowledge
    memory.statements = statements
    return memory
  }
}
