import Foundation

/// Only the OS boundary is substituted in host checks; the queue and the
/// summary's processing/persistence paths remain production code.
@MainActor
protocol SummaryBackgroundScheduling: AnyObject {
  var isForeground: Bool { get }
  func registerContinuedProcessing()
  func scheduleDeferred(requiresNetwork: Bool?, onFailure: @escaping @MainActor (String) -> Void)
  func begin(jobID: UUID, requestsContinuedProcessing: Bool, onExpiration: @escaping @MainActor () -> Void,
    onFailure: @escaping @MainActor (String) -> Void)
  /// Keeps the app running for work a person started that is not a summary
  /// itself, such as writing down a recording that was just stopped.
  func beginLease(jobID: UUID, title: String, step: String, onExpiration: @escaping @MainActor () -> Void)
  func report(jobID: UUID, step: String)
  func finish(jobID: UUID, success: Bool)
}

extension SummaryBackgroundScheduling {
  func registerContinuedProcessing() {}
  func beginLease(jobID: UUID, title: String, step: String, onExpiration: @escaping @MainActor () -> Void) {}
}
