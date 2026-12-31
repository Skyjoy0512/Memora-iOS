import Foundation

extension MemoraModel {
  func renameMeeting(_ id: UUID, title: String) {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    updateMeeting(id) {
      $0.title = trimmed
      $0.updatedAt = .now
    }
  }

  /// Notes and summary come from an editor that keeps a draft; the caller is
  /// told whether the record was stored, and only then is the draft cleared.
  @discardableResult
  func updateMeetingNotes(_ id: UUID, notes: String) async -> Bool {
    await commitMeetingChange(id) {
      $0.notes = notes
      $0.updatedAt = .now
    }
  }

  @discardableResult
  func updateMeetingSummary(_ id: UUID, summary: String) async -> Bool {
    let stored = await commitMeetingChange(id) {
      $0.summary = summary
      $0.updatedAt = .now
    }
    if stored { knowledgeSourceChanged(meetingID: id) }
    return stored
  }

  func updateMeetingList(_ id: UUID, _ keyPath: WritableKeyPath<Meeting, [String]>, items: [String]) {
    guard updateMeeting(id, change: {
      $0[keyPath: keyPath] = items
      $0.updatedAt = .now
    }) else { return }
    knowledgeSourceChanged(meetingID: id)
  }

  /// Corrects a speaker name. With `appliesToAllSegments` (the default from the
  /// edit sheet) every line still carrying the old name is corrected at once, so
  /// renaming a speaker does not take one tap per line.
  @discardableResult
  func renameSpeaker(
    meetingID: UUID,
    segmentID: UUID,
    name: String,
    appliesToAllSegments: Bool = false
  ) async -> Bool {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !isRestoring, isStoreWritable(),
          let meetingIndex = meetings.firstIndex(where: { $0.id == meetingID }),
          let segmentIndex = meetings[meetingIndex].transcript.firstIndex(where: { $0.id == segmentID }) else { return false }

    let original = meetings[meetingIndex].transcript[segmentIndex].speaker
    let originalID = meetings[meetingIndex].transcript[segmentIndex].speakerID
    let canGroup = originalID != nil || meetings[meetingIndex].transcript[segmentIndex].speakerIsCertain
    let ownVoice = currentSpeakerTaskEvidence(for: meetings[meetingIndex])
    let stored = await commitMeetingChange(meetingID) { record in
      let before = record.transcript
      for index in record.transcript.indices {
        let sameSpeaker = originalID.map { record.transcript[index].speakerID == $0 }
          ?? (record.transcript[index].speaker == original)
        if record.transcript[index].id == segmentID || (appliesToAllSegments && canGroup && sameSpeaker) {
          record.transcript[index].speaker = trimmed
          record.transcript[index].speakerIsCertain = true
          record.transcript[index].identificationStatus = .manual
        }
      }
      Self.followSpeakerNames(before: before, in: &record)
      record.updatedAt = .now
    }
    if stored {
      keepSpeakerTaskEvidence(ownVoice, in: meetingID)
      knowledgeSourceChanged(meetingID: meetingID)
      reconsiderTaskOwners(in: meetingID)
    }
    return stored
  }

  /// Corrects the body of one transcript segment, leaving the speaker as is.
  @discardableResult
  func updateTranscriptSegment(meetingID: UUID, segmentID: UUID, text: String) async -> Bool {
    guard let meetingIndex = meetings.firstIndex(where: { $0.id == meetingID }),
          let segmentIndex = meetings[meetingIndex].transcript.firstIndex(where: { $0.id == segmentID }) else { return false }
    let stored = await commitMeetingChange(meetingID) {
      $0.transcript[segmentIndex].text = text.trimmingCharacters(in: .whitespacesAndNewlines)
      $0.updatedAt = .now
    }
    if stored { knowledgeSourceChanged(meetingID: meetingID) }
    return stored
  }

  @discardableResult
  func updateMeeting(_ id: UUID, change: (inout Meeting) -> Void) -> Bool {
    guard !Task.isCancelled, !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
    var updated = meetings[index]
    change(&updated)
    guard updated != meetings[index] else { return true }
    var candidate = meetings
    candidate[index] = updated
    // Callers use success to start follow-up work or discard their drafts.
    // Publish only the snapshot that actually reached the ordered store.
    guard persistBatch(meetings: candidate, { [] }) else { return false }
    meetingSearchTexts.removeValue(forKey: id)
    publishMeetingUpdate(candidate, at: index, previous: meetings[index])
    return true
  }

  /// Applies an edit and waits for it to be stored, reporting whether it landed.
  /// Used where a draft is cleared afterwards, so the draft is kept when the
  /// record could not be written.
  @discardableResult
  func commitMeetingChange(_ id: UUID, change: (inout Meeting) -> Void) async -> Bool {
    guard !Task.isCancelled, !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
    let original = meetings[index]
    let generation = aiWorkspaceGeneration
    var updated = original
    change(&updated)
    // Encoding can outlast another edit or a processing tick. Rebuild from the
    // latest collection, but never replay the caller's mutation closure.
    for _ in 0..<3 {
      guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
            aiWorkspaceGeneration == generation, let currentIndex = meetings.firstIndex(where: { $0.id == id }) else { return false }
      guard let rebased = Self.rebaseMeetingEdit(original: original, updated: updated, current: meetings[currentIndex]) else {
        break
      }
      let base = meetings
      var candidate = base
      candidate[currentIndex] = rebased
      // One record is encoded here, off the main actor, and the save reuses it:
      // a long transcript is not written while the frame is waiting.
      let edited = candidate[currentIndex]
      let payload: Data
      do {
        payload = try await Task.detached(priority: .userInitiated) {
          try RecordStore.encoded(edited)
        }.value
      } catch {
        return persistBatch { throw error }
      }
      guard !Task.isCancelled, !isRestoring, !isStoreProtected, currentTeamID == nil,
            aiWorkspaceGeneration == generation else { return false }
      guard meetings == base else { continue }
      guard persistBatch(meetings: candidate, prepared: [edited.id: payload], { [] }) else { return false }
      meetingSearchTexts.removeValue(forKey: id)
      publishMeetingUpdate(candidate, at: currentIndex, previous: base[currentIndex])
      return true
    }
    persistenceFailureMessage = "記録が更新されたため保存を止めました。書きかけの内容を確認して、もう一度保存してください。"
    return false
  }

  private static func rebaseMeetingEdit(original: Meeting, updated: Meeting, current: Meeting) -> Meeting? {
    guard original.id == updated.id, original.id == current.id else { return nil }
    // Inline editors author these fields. Keep newer processing state and
    // unrelated edits; unknown mutation shapes retain the strict whole-record gate.
    var remainder = updated
    remainder.notes = original.notes
    remainder.summary = original.summary
    remainder.transcript = original.transcript
    remainder.updatedAt = original.updatedAt
    guard remainder == original else { return current == original ? updated : nil }
    var result = current
    var changed = false
    if updated.notes != original.notes {
      guard current.notes == original.notes || current.notes == updated.notes else { return nil }
      result.notes = updated.notes
      changed = true
    }
    if updated.summary != original.summary {
      guard current.summary == original.summary || current.summary == updated.summary else { return nil }
      result.summary = updated.summary
      changed = true
    }
    if updated.transcript != original.transcript {
      guard current.transcript == original.transcript || current.transcript == updated.transcript else { return nil }
      result.transcript = updated.transcript
      changed = true
    }
    if changed, let timestamp = updated.updatedAt {
      result.updatedAt = max(current.updatedAt ?? .distantPast, timestamp)
    }
    return result
  }

  /// Changes a record in memory only, for passing state such as a progress
  /// label. Writing every record (transcripts included) for each tick is what
  /// made a streaming summary slow the app down; the finished result is saved.
  func updateMeetingTransiently(_ id: UUID, change: (inout Meeting) -> Void) {
    guard let index = meetingPosition(id) else { return }
    isApplyingTransientMeetingUpdate = true
    transientMeetingUpdateIndex = index
    defer {
      isApplyingTransientMeetingUpdate = false
      transientMeetingUpdateIndex = nil
    }
    change(&meetings[index])
  }
}
