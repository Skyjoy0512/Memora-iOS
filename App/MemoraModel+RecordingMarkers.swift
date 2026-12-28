import Foundation

extension MemoraModel {
  @discardableResult
  func addRecordingMarker() -> Bool {
    guard isRecording, !isRecordingPaused, !isSavingCapture,
          let timestamp = recorder.recordedDuration else { return false }
    guard let markers = RecordingMarker.adding(at: timestamp, to: recordingMarkers) else {
      announce("直前のマークから1秒以上あけて追加してください")
      return false
    }
    guard saveRecordingMarkers(markers) else { return false }
    announce("\(MemoraFormat.duration(timestamp))に重要マークを追加しました")
    return true
  }

  func removeRecordingMarker(_ id: UUID) {
    guard isRecording, !isSavingCapture, recordingMarkers.contains(where: { $0.id == id }) else { return }
    _ = saveRecordingMarkers(recordingMarkers.filter { $0.id != id })
  }

  func removeMeetingRecordingMarker(meetingID: UUID, markerID: UUID) {
    guard let index = meetings.firstIndex(where: { $0.id == meetingID }),
          let markerIndex = meetings[index].recordingMarkers.firstIndex(where: { $0.id == markerID }) else { return }
    let removed = meetings[index].recordingMarkers[markerIndex]
    var candidate = meetings
    candidate[index].recordingMarkers.removeAll { $0.id == markerID }
    candidate[index].updatedAt = .now
    guard persistMeetings(candidate) else { return }
    meetings = candidate
    announce("重要マークを削除しました")
    scheduleUndo(UndoAction(message: "重要マークを削除しました") { [weak self] in
      guard let self, let current = self.meetings.firstIndex(where: { $0.id == meetingID }),
            !self.meetings[current].recordingMarkers.contains(where: { $0.id == markerID }) else { return false }
      var restored = self.meetings
      restored[current].recordingMarkers.insert(removed, at: min(markerIndex, restored[current].recordingMarkers.count))
      restored[current].updatedAt = .now
      guard self.persistMeetings(restored) else { return false }
      self.meetings = restored
      return true
    } finalize: {})
  }

  private func saveRecordingMarkers(_ markers: [RecordingMarker]) -> Bool {
    guard var draft = recordingDraft else {
      recordingErrorMessage = "録音の保存準備ができていないため、重要マークを追加できません。録音を終了して保存してください。"
      return false
    }
    draft.markers = markers.isEmpty ? nil : markers
    draft.title = recordingTitle
    draft.note = recordingNote
    guard persistRecordingDraftNow(draft) else { return false }
    recordingDraft = draft
    recordingMarkers = markers
    return true
  }
}
