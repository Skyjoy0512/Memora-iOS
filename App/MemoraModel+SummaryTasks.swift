import Foundation

extension MemoraModel {
  /// Sorts a summary's actions: the person's own go on the list, unclear ones
  /// wait to be asked about, everyone else's stay with the record.
  func taskIntake(_ actions: [SummaryActionItem], meetingID: UUID, meetingDate: Date) -> TaskIntakePlan {
    guard let record = meeting(id: meetingID) else { return TaskIntakePlan(tasks: tasks) }
    return TaskIntakePlan.make(actions, record: intakeRecord(record, date: meetingDate), names: ownerNames, tasks: tasks)
  }

  var ownerNames: [String] {
    [profile.name, account?.displayName ?? ""].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  }

  /// Tasks made from this record, and the ones it carried on from an earlier
  /// record of the same meeting. Only for showing: a carried task still belongs
  /// to the record it came from, with that record's permissions.
  func tasksShown(inMeeting id: UUID) -> [MemoraTask] {
    tasks(forMeeting: id) + tasks.filter { $0.meetingID != id && $0.trail?.laterMeetingIDs?.contains(id) == true }
  }

  /// Voices got names, or the registered voice was found: decide again what the
  /// app could not decide before. Never touches what the person settled.
  func reconsiderTaskOwners(in meetingID: UUID) {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), let record = meeting(id: meetingID) else { return }
    let updated = TaskIntakePlan.reconsidered(record: intakeRecord(record, date: record.createdAt), names: ownerNames, tasks: tasks)
    guard updated != tasks, persistNow(updated, forKey: StorageKey.tasks) else { return }
    tasks = updated
    prepareTaskDrafts(meetingID: meetingID)
  }

  private func intakeRecord(_ record: Meeting, date: Date) -> TaskIntakePlan.Record {
    let earlier = earlierRecords(seriesID: record.calendarSeriesID, eventID: record.calendarEventID,
                                 title: record.displayTitle, folderID: record.folderIDs.first)
      // A new date must not travel into a record that may be sent further.
      .filter { $0.id != record.id && $0.createdAt < record.createdAt && !Self.opens($0.effectivePrivacy, beyond: record.effectivePrivacy) }
    return TaskIntakePlan.Record(id: record.id, date: date, transcript: record.transcript,
      ownVoiceID: currentSpeakerTaskEvidence(for: record)?.speakerID,
      participantNames: participants(in: record.id).map(\.name), earlierIDs: Set(earlier.map(\.id)))
  }

  private static func opens(_ privacy: RecordPrivacy, beyond other: RecordPrivacy) -> Bool {
    (privacy.allowsCloudAI && !other.allowsCloudAI)
      || (privacy.allowsAutomaticAgentAccess && !other.allowsAutomaticAgentAccess)
      || (privacy.allowsAutomaticWebhook && !other.allowsAutomaticWebhook)
      || (privacy.allowsTeamSharing && !other.allowsTeamSharing)
      || privacy.classification.rank < other.classification.rank
  }
}
