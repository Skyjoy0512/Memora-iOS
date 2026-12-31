import Foundation

/// Keeps the app running from the end of a recording until its summary is
/// written, even when the person leaves the app straight away. iOS grants the
/// time only while the app is open, so it is asked for when the work begins and
/// carried over to the summary that follows.
extension MemoraModel {
  func beginProcessingLease(for meetingID: UUID) {
    guard summaryBackgroundScheduler.isForeground, processingLeases[meetingID] == nil else { return }
    let lease = UUID()
    processingLeases[meetingID] = lease
    summaryBackgroundScheduler.beginLease(jobID: lease, title: "文字起こし", step: "音声を聞いています") { [weak self] in
      // The time is up. The work itself is left alone: it goes on when the app
      // is opened again, from the part that is already written down.
      if self?.processingLeases[meetingID] == lease { self?.processingLeases[meetingID] = nil }
    }
  }

  func reportProcessingLease(for meetingID: UUID, step: String) {
    guard let lease = processingLeases[meetingID] else { return }
    summaryBackgroundScheduler.report(jobID: lease, step: step)
  }

  /// Gives the time back as soon as nothing is left to do for the record.
  func settleProcessingLeases() {
    for (meetingID, lease) in processingLeases where !isWorkLeft(for: meetingID) {
      processingLeases[meetingID] = nil
      summaryBackgroundScheduler.finish(jobID: lease, success: meeting(id: meetingID)?.transcript.isEmpty == false)
    }
  }

  private func isWorkLeft(for meetingID: UUID) -> Bool {
    processing.isActive(meetingID) || speakerAnalysisIDs.contains(meetingID)
      || pendingSummaryJobs.contains { $0.meetingID == meetingID && $0.requiresUserRetry != true }
  }
}
