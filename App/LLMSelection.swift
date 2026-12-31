import Foundation

/// The provider and model a cloud request goes to. Read once when a request
/// starts, so a settings change mid-answer cannot mix two providers.
struct LLMSelection: Hashable, Sendable, Codable {
  var provider: LLMProvider
  var modelID: String
  var displayName: String? = nil
  /// A server other than the provider's own, such as Memora Intelligence.
  var endpoint: URL? = nil
  /// The keychain item holding the credential for `endpoint`.
  var credentialAccount: String? = nil
  var supportsToolCalling = true

  var baseURL: URL { endpoint ?? provider.baseURL }
  var keychainAccount: String { credentialAccount ?? provider.keychainAccount }
  static let bridgeCredentialAccount = "bridge.device.token"
  /// Marks a model reached with a ChatGPT sign-in instead of an API key. The
  /// keychain item under this name says only that the sign-in may be used, so
  /// no token is ever read or sent through the API-key path.
  static let chatGPTPlanAccount = "chatgpt.plan.ready"
  var isChatGPTPlan: Bool { credentialAccount == Self.chatGPTPlanAccount && endpoint == nil }
  var isMemoraIntelligence: Bool { credentialAccount == MemoraIntelligence.tokenAccount }
  var isBridge: Bool { credentialAccount == Self.bridgeCredentialAccount && endpoint != nil }

  var summaryDestination: String {
    if isBridge { return "Memora Bridge · \(baseURL.host ?? baseURL.absoluteString)" }
    if isChatGPTPlan { return "ChatGPT · \(baseURL.host ?? baseURL.absoluteString)" }
    let name = isMemoraIntelligence ? "Memora Intelligence" : provider.label
    return "\(name) · \(baseURL.host ?? baseURL.absoluteString)"
  }

  /// The name shown in an answer's details: the suggested name when the id is
  /// one of the suggestions, otherwise the id itself.
  var modelLabel: String {
    if endpoint != nil, let displayName { return displayName }
    if isChatGPTPlan { return "ChatGPT · \(displayName ?? modelID)" }
    let name = displayName ?? provider.suggestedModels.first { $0.id == modelID }?.name ?? modelID
    return "\(provider.label) · \(name)"
  }
}
