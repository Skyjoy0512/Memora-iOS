import Foundation

/// UTF-8 byte fallback deliberately overestimates ordinary byte-tokenizer
/// input. It is a planning bound, never a provider token count or billable usage.
struct SummaryTokenBudget {
  var contextTokens: Int
  var sourceCapacity: Int
  var usesReviewedContext: Bool

  init?(capabilities: ModelCapabilities, outputReservation: Int, instructionText: String,
        requestOverheadBytes: Int = 2_048) {
    let context = capabilities.contextWindowTokens
    guard context > 0, context <= 16_000_000, outputReservation > 0 else { return nil }
    let framingAndSafety = max(2_048, context / 10)
    let contextCapacity = context - Self.upperBound(instructionText) - outputReservation - framingAndSafety
    // A model can have a large context but a smaller HTTP/body byte ceiling
    // (OpenCode reports 96,000 bytes). Leave room for separators and JSON.
    let overhead = max(0, requestOverheadBytes)
    let byteCapacity = capabilities.maximumRequestBytes - Self.upperBound(instructionText) - overhead
    let capacity = min(contextCapacity, byteCapacity)
    guard capacity >= 256 else { return nil }
    contextTokens = context
    sourceCapacity = capacity
    usesReviewedContext = capabilities.isVerified || capabilities.source == .userOverride
      || capabilities.source == .bridgeReported
  }

  static func upperBound(_ text: String) -> Int { text.utf8.count }
}
