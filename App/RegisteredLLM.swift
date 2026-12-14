import Foundation

/// A saved choice, not a provider catalog entry. Names belong to the user.
struct RegisteredLLM: Identifiable, Codable, Hashable {
  var id: UUID = UUID()
  var provider: LLMProvider
  var modelID: String
  var name: String
  var endpoint: URL? = nil
  var credentialAccount: String? = nil
  var supportsToolCalling: Bool? = false

  var selection: LLMSelection {
    LLMSelection(provider: provider, modelID: modelID, displayName: name,
      endpoint: endpoint, credentialAccount: credentialAccount,
      supportsToolCalling: supportsToolCalling ?? true)
  }

  var keychainAccount: String { credentialAccount ?? provider.keychainAccount }
  var isBridge: Bool { endpoint != nil && credentialAccount == BridgeStore.tokenAccount }
}
