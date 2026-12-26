import Foundation

extension MemoraModel {
  /// This reconciles current state, never a suspended job's snapshot. It changes
  /// only orphaned status/notice fields and never resumes a read or removes files.
  @discardableResult
  func recoverInterruptedProjectSources(includingPending: Bool = false) -> Bool {
    guard currentTeamID == nil, !isRestoring, !isStoreProtected else { return false }
    var candidate = projectSources
    var changed: [ProjectCitation.Target] = []
    for index in candidate.indices where candidate[index].summaryStatus == .processing &&
      !projectSourceProcessingIDs.contains(candidate[index].id) {
      candidate[index].summaryStatus = .failed
      candidate[index].summaryError = "要約が途中で止まりました。元の文は残っています。もう一度お試しください。"
      changed.append(.source(candidate[index].id))
    }
    for index in candidate.indices where (candidate[index].processingStatus == .processing ||
      (includingPending && candidate[index].processingStatus == .pending && sourcePreparationJobs[candidate[index].id] == nil)) &&
      !projectSourceProcessingIDs.contains(candidate[index].id) {
      candidate[index].processingStatus = candidate[index].kind == .youtube ? .unavailable : .failed
      candidate[index].errorInformation = "処理が途中で止まりました。資料は残っています。自動では再開しません。必要なら、もう一度お試しください。"
      changed.append(.source(candidate[index].id))
    }
    guard !changed.isEmpty else { return true }
    guard persistNow(candidate, forKey: StorageKey.projectSources) else { return false }
    projectSources = candidate
    invalidateProjectEvidence(changed)
    return true
  }
}
