import Foundation

/// Shared catalog and user overrides stay authoritative. The facade adds no
/// second model table and never probes a billable API to discover capabilities.
enum ModelCapabilityRegistry {
  private final class ReportedLimitStore: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: ModelReportedLimit] = [:]
    func replace(_ values: [String: ModelReportedLimit]) {
      lock.lock(); self.values = values; lock.unlock()
    }
    func value(for key: String) -> ModelReportedLimit? {
      lock.lock(); defer { lock.unlock() }; return values[key]
    }
  }

  private static let reportedStore = ReportedLimitStore()
  /// Installed by BridgeStore; host checks leave it nil. Called once when a
  /// summary starts without capability data, then falls back to safe limits.
  nonisolated(unsafe) static var bridgeRefresher: (@Sendable () async -> Void)?

  static func updateReportedLimits(_ limits: [String: ModelReportedLimit]) {
    reportedStore.replace(limits)
  }

  static func reportedLimit(for llm: LLMSelection) -> ModelReportedLimit? {
    reportedStore.value(for: "\(llm.provider.rawValue):\(llm.modelID)")
  }

  static func refreshBridgeIfNeeded() async {
    await bridgeRefresher?()
  }

  static func capabilities(for llm: LLMSelection, overrides: [String: ModelCapabilityOverride] = ModelCapabilityOverrides.stored()) -> ModelCapabilities {
    ModelCapabilities.resolve(llm: llm, overrides: overrides, reported: reportedLimit(for: llm))
  }

  /// A summary needs a bounded output envelope, not the full reported model
  /// limit. Reserving 128k for a large-output model only shrinks the source
  /// budget (and can add parts) without a matching summary need.
  private static let summaryOutputReservationLimit = 16_384

  static func outputReservation(for llm: LLMSelection) -> Int {
    if llm.provider == .anthropic { return 16_000 }
    let capability = capabilities(for: llm)
    if llm.provider == .deepSeek, capability.reasoningControlSupport == .supported { return 65_536 }
    if capability.source == .bridgeReported || capability.isVerified {
      return max(1_024, min(capability.maximumOutputTokens, summaryOutputReservationLimit))
    }
    return 16_384
  }
}
