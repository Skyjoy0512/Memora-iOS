import Foundation

extension MemoraModel {
  /// The services this iPhone holds a key for, in the order they are listed
  /// everywhere else.
  var connectedAIProviders: [LLMProvider] {
    LLMProvider.allCases.filter { EngineAvailability.hasKey($0.keychainAccount) }
  }

  /// Checks a pasted key, saves it and starts using its service. A key that
  /// does not work is never saved, so an older working one stays in place.
  ///
  /// Returns the service that was connected: an OpenCode key with a monthly
  /// plan becomes OpenCode Go.
  func connectAI(key text: String, provider chosen: LLMProvider) async throws -> LLMProvider {
    let key = AIKeyDetector.clean(text)
    guard AIKeyDetector.looksLikeKey(key) else { throw AIAnswerFailure.unauthorized }
    guard await CloudAIConsentGate.ensureConsent(entry: .keyRegistration, company: .llm(chosen),
                                                 content: .languageModel) else {
      throw AIAnswerFailure.consentDenied
    }
    let provider = try await LLMModelListService.service(for: key, provider: chosen)
    // The key works even if the list cannot be read right now.
    let models = (try? await LLMModelListService.fetchCatalog(for: provider, key: key)) ?? []
    try Task.checkCancellation()
    guard KeychainStore.set(key, forKey: provider.keychainAccount) else { throw AIAnswerFailure.missingKey }
    LLMModelListService.rememberLimits(models, provider: provider)
    guard let option = Self.modelToStartWith(provider: provider, models: models) else {
      throw AIAnswerFailure.modelUnavailable
    }
    startUsing(provider: provider, option: option)
    return provider
  }

  /// Switches to a service that already has a key, with the model last used.
  func useConnectedAI(_ provider: LLMProvider) {
    guard EngineAvailability.hasKey(provider.keychainAccount) else { return }
    startUsing(provider: provider, option: LLMModelOption(id: Self.storedModelID(for: provider),
                                                          name: modelName(of: provider)))
  }

  /// The name shown for that model, preferring the one the person gave it.
  func modelName(of provider: LLMProvider) -> String {
    let id = aiProvider == provider ? aiModelID : Self.storedModelID(for: provider)
    let registered = registeredLLMs.models.first {
      $0.provider == provider && $0.modelID == id && $0.endpoint == nil && $0.credentialAccount == nil
    }
    return registered?.name ?? provider.suggestedModels.first { $0.id == id }?.name ?? id
  }

  /// Whether this build or the provider's own list describes the model. Only
  /// then are actions such as adding a task handed to it.
  static func knownToRunTools(provider: LLMProvider, modelID: String) -> Bool {
    let known = ModelCapabilities.resolve(provider: provider, modelID: modelID, hasCustomEndpoint: false, overrides: [:])
    return known.source != .conservative && known.supportsToolCalling
  }

  /// A model chosen before stays, as long as the new key can still call it.
  private static func modelToStartWith(provider: LLMProvider, models: [LLMCatalogModel]) -> LLMModelOption? {
    let last = storedModelID(for: provider)
    if let listed = models.first(where: { $0.id == last }) {
      return provider.suggestedModels.first { $0.id == last } ?? LLMModelOption(id: listed.id, name: listed.name)
    }
    return LLMModelCatalog.recommended(for: provider, in: models)
  }

  private func startUsing(provider: LLMProvider, option: LLMModelOption) {
    if aiProvider != provider { aiProvider = provider }
    aiModelID = option.id
    aiEngine = .cloud
    registeredLLMs.registerAndSelect(provider: provider, modelID: option.id, name: option.name,
      supportsToolCalling: Self.knownToRunTools(provider: provider, modelID: option.id))
  }

  // MARK: - ChatGPT sign-in

  var isChatGPTPlanReady: Bool { ChatGPTPlanAccess.isReady }

  /// Signs in with ChatGPT and starts using it for summaries and Ask AI. The
  /// Memora account stays as it is: this connects an AI, not a profile.
  /// Returns what to tell the person when it did not work.
  func connectChatGPTPlan() async -> String? {
    guard FeatureFlags.isChatGPTSignInEnabled, !isChatGPTSigningIn else { return nil }
    guard await CloudAIConsentGate.ensureConsent(entry: .keyRegistration, company: .openAI,
                                                 content: .languageModel) else { return nil }
    isChatGPTSigningIn = true
    defer { isChatGPTSigningIn = false }
    if !ChatGPTPlanAccess.isReady {
      switch await ChatGPTSignInCoordinator().signIn() {
      case .connected(_, _, _, let planUsage):
        guard planUsage else {
          return "ログインはできましたが、このChatGPTの契約は、ほかのアプリでは使えません。"
        }
      case .failed(let message):
        return message
      case .cancelled, .signedOut:
        return nil
      }
    }
    do {
      let models = try await loadChatGPTPlanModels()
      guard let first = models.first else { return AIAnswerFailure.modelUnavailable.message }
      let kept = registeredLLMs.models.first { $0.isChatGPTPlan }
      useChatGPTPlan(models.first { $0.id == kept?.modelID } ?? first)
      return nil
    } catch let failure as AIAnswerFailure {
      return failure.message
    } catch {
      return AIAnswerFailure.chatGPTSignInNeeded.message
    }
  }

  func loadChatGPTPlanModels() async throws -> [LLMModelOption] {
    try await ChatGPTModelCatalog.fetch(accessToken: try await ChatGPTPlanAccess.accessToken())
  }

  /// One registration is kept for the sign-in and its model is replaced, so
  /// features set to use ChatGPT keep doing so with the new model.
  func useChatGPTPlan(_ option: LLMModelOption) {
    if var kept = registeredLLMs.models.first(where: \.isChatGPTPlan) {
      kept.modelID = option.id
      kept.name = option.name
      if registeredLLMs.save(kept) { registeredLLMs.select(kept.id) }
      return
    }
    registeredLLMs.registerAndSelect(provider: .openAI, modelID: option.id, name: option.name,
      credentialAccount: LLMSelection.chatGPTPlanAccount)
  }
}
