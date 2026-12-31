import Foundation

extension MemoraModel {
  /// See `SpeakerNameReplacement`. A hook of its own so a name change and the
  /// summary that follows it are stored together.
  static func followSpeakerNames(before: [TranscriptSegment], in record: inout Meeting) {
    SpeakerNameReplacement.follow(before: before, in: &record)
  }

  /// The person can always take a picture off, put another one on the cover or
  /// correct the sentence. The written summary stays as it is.
  @discardableResult
  func updateSummaryPresentation(_ meetingID: UUID, change: (inout SummaryPresentation) -> Void) -> Bool {
    updateMeeting(meetingID) { record in
      guard let index = record.summaryVersions.firstIndex(where: { $0.id == record.activeSummaryVersionID }),
            var presentation = record.summaryVersions[index].presentation else { return }
      change(&presentation)
      record.summaryVersions[index].presentation = presentation.isEmpty ? nil : presentation
    }
  }

  func removeSummaryView(_ view: SummaryView, from meetingID: UUID) {
    guard let before = meeting(id: meetingID)?.activeSummaryVersion?.presentation,
          updateSummaryPresentation(meetingID, change: { $0.views.removeAll { $0.id == view.id } }) else { return }
    scheduleUndo(UndoAction(message: "絵を外しました", undo: { [weak self] in
      self?.updateMeeting(meetingID) { record in
        guard let index = record.summaryVersions.firstIndex(where: { $0.id == record.activeSummaryVersionID }) else { return }
        record.summaryVersions[index].presentation = before
      } ?? true
    }, finalize: {}))
  }

  func putOnCover(_ view: SummaryView, of meetingID: UUID) {
    updateSummaryPresentation(meetingID) { presentation in
      guard let index = presentation.views.firstIndex(where: { $0.id == view.id }) else { return }
      presentation.views.insert(presentation.views.remove(at: index), at: 0)
      presentation.line = view.title
      presentation.note = nil
    }
  }
}
