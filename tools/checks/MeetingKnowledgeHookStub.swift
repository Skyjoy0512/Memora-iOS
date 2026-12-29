import Foundation

// The edit checks compile the production extension without the Intelligence
// Layer. This keeps the hook visible while leaving knowledge out of the test.
extension MemoraModel {
  func knowledgeSourceChanged(meetingID: UUID) {}
  /// Drafts are prepared from the same place after a summary is saved.
  func prepareTaskDrafts(meetingID: UUID) {}
}
