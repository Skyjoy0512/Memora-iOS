import Foundation

// Source storage and summary checks compile the production source paths without
// the Intelligence Layer. These two hooks stay visible and do nothing there.
extension MemoraModel {
  func sourceKnowledgeChanged(previous: ProjectSource, current: ProjectSource) {}
  func scheduleKnowledgeExtraction(sourceID: UUID) {}
}

extension MemoraModel {
  func removeKnowledge(forSource sourceID: UUID) async {}
  func removeKnowledge(forMeeting meetingID: UUID) async {}
}
