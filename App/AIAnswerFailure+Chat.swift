import Foundation

extension AIAnswerFailure {
  /// A connection that never reached a service reads as one short status,
  /// without advice or provider detail.
  var isUnavailableConnection: Bool {
    self == .network || self == .connectionLost
  }

  /// Settings that can actually fix the failure, if any.
  var settingsCategory: SettingsCategory? {
    switch self {
    case .noEngine, .contextTooLarge, .unsupportedLanguage, .notBundled,
         .missingKey, .serviceNotConnected, .chatGPTSignInNeeded, .chatGPTLimitReached, .unauthorized, .modelUnavailable,
         .unsupportedProvider:
      .aiModel
    case .recordAccessDenied:
      .privacy
    default:
      nil
    }
  }
}
