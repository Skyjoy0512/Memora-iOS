import Foundation

/// Gathers what the page of one person shows from the notes they were in.
/// Nothing is sent anywhere and nothing is stored.
extension MemoraModel {
  /// Changes only when the page would say something else.
  func personPageKey(_ memory: PersonMemory) -> Int {
    var hasher = Hasher()
    for meeting in memory.meetings.prefix(Self.personPageMeetings) {
      hasher.combine(meeting.id)
      hasher.combine(meeting.updatedAt)
      hasher.combine(meeting.activeSummaryVersion?.id)
      hasher.combine(meeting.decisions)
      hasher.combine(meeting.openQuestions)
    }
    hasher.combine(memory.person.hiddenTopics)
    hasher.combine(memory.person.topicNames)
    for task in tasks where PersonTaskAssociation.isAssigned(task, to: memory.person.id) { hasher.combine(task.title) }
    return hasher.finalize()
  }

  func personPage(_ memory: PersonMemory) -> PersonPage {
    let person = memory.person
    let taken = Dictionary(grouping: tasks.filter { PersonTaskAssociation.isAssigned($0, to: person.id) }, by: \.meetingID)
    let isSpoken = speaks(person)
    let records = memory.meetings.prefix(Self.personPageMeetings).map { meeting -> PersonPage.Record in
      let version = meeting.activeSummaryVersion
      let titles = (version?.presentation?.views ?? []).compactMap(\.topic) + (version?.knowledge?.topics.map(\.title) ?? [])
      var seen = Set<String>()
      return PersonPage.Record(
        id: meeting.id, title: meeting.displayTitle, date: meeting.createdAt,
        topics: titles.filter { seen.insert(NoteContinuation.key($0)).inserted },
        quotes: quotes(in: meeting, isSpoken: isSpoken),
        tasks: (taken[meeting.id] ?? []).map(\.title),
        line: version?.presentation?.line,
        decisions: meeting.decisions, openQuestions: meeting.openQuestions)
    }
    return PersonPage.make(records: records, hidden: person.hiddenTopics ?? [], names: person.topicNames ?? [:])
  }

  /// Promises between the two of you: one's own first, then theirs, then what
  /// nobody has taken. Someone else's homework is not listed.
  func openPromises(_ memory: PersonMemory) -> [MemoraTask] {
    let own = TaskOwnership.ownedTasks(memory.sharedTasks, names: ownerNames)
    let ownIDs = Set(own.map(\.id))
    let nobody = memory.sharedTasks.filter { task in
      !ownIDs.contains(task.id) && task.relationships.assigneePersonID == nil
        && (task.assignee ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    return own + memory.assignedTasks + nobody
  }

  /// A line counts as theirs only where the speaker is certain and nobody else
  /// has the same name.
  func speaks(_ person: Person) -> (TranscriptSegment) -> Bool {
    let name = PersonIdentity.normalized(person.name)
    let isUnique = people.filter { PersonIdentity.normalized($0.name) == name }.count == 1
    return { segment in
      segment.speakerID == person.id.uuidString
        || (segment.speakerIsCertain && isUnique && PersonIdentity.normalized(segment.speaker) == name)
    }
  }

  private static var personPageMeetings: Int { 30 }

  /// Their own words under the subject the summary put them under.
  private func quotes(in meeting: Meeting, isSpoken: (TranscriptSegment) -> Bool) -> [PersonPage.Quote] {
    guard let knowledge = meeting.activeSummaryVersion?.knowledge else { return [] }
    let titles = Dictionary(knowledge.topics.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
    var topics: [String: String] = [:]
    for fact in knowledge.facts where fact.status.isVisible {
      guard let title = fact.relatedTopicID.flatMap({ titles[$0] }) else { continue }
      for reference in fact.sourceReferences ?? [] where topics[reference.sourceSegmentID] == nil {
        topics[reference.sourceSegmentID] = title
      }
    }
    guard !topics.isEmpty else { return [] }
    return meeting.transcript.compactMap { segment in
      guard let topic = topics[segment.id.uuidString], isSpoken(segment) else { return nil }
      return PersonPage.Quote(id: segment.id, meetingID: meeting.id, meetingTitle: meeting.displayTitle,
                              date: meeting.createdAt, time: segment.timestamp, text: segment.text, topic: topic)
    }
  }
}
