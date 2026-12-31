import Foundation

/// Loads the models a key can actually call, so the picker is not limited to
/// suggestions that may have been renamed since this build.
enum LLMModelListService {
  private static let session = CloudHTTPTransport.hardenedSession()

  static func fetchModels(for provider: LLMProvider) async throws -> [String] {
    guard let key = KeychainStore.string(forKey: provider.keychainAccount), !key.isEmpty else {
      throw AIAnswerFailure.missingKey
    }
    let models = try await fetchCatalog(for: provider, key: key)
    rememberLimits(models, provider: provider)
    return models.map(\.id).sorted()
  }

  static func fetchCatalog(for provider: LLMProvider, key: String) async throws -> [LLMCatalogModel] {
    let data = try await load(provider.modelListURL, provider: provider, key: key)
    return try LLMModelCatalog.models(from: data, provider: provider)
  }

  /// Asks the provider whether this key works. Nothing about the person or a
  /// note is sent, and no answer is written, so it costs nothing.
  static func checkKey(_ key: String, for provider: LLMProvider) async throws {
    guard provider == .openCode else {
      _ = try await load(provider.keyCheckURL, provider: provider, key: key)
      return
    }
    // OpenCode answers 401 to a wrong key and 403 to a real key that may not
    // read this list, such as one made for a single purpose. The second still
    // writes summaries, so only the first is refused.
    let (_, response) = try await send(provider.keyCheckURL, provider: provider, key: key)
    if (response as? HTTPURLResponse)?.statusCode == 403 { return }
    try CloudAIService.validate(response)
  }

  /// Finds which OpenCode service a key belongs to. The monthly plan comes
  /// first: someone who pays for it should not be charged from a balance.
  static func service(for key: String, provider: LLMProvider) async throws -> LLMProvider {
    if provider == .openCode {
      let (_, response) = try await send(LLMProvider.openCodeGo.keyCheckURL, provider: .openCodeGo, key: key)
      let status = (response as? HTTPURLResponse)?.statusCode
      if status == 200 { return .openCodeGo }
      if status == 401 { throw AIAnswerFailure.unauthorized }
    }
    try await checkKey(key, for: provider)
    return provider
  }

  /// How much of the monthly plan is used, or nil when it cannot be read.
  static func goUsage() async -> OpenCodeGoUsage? {
    guard let key = KeychainStore.string(forKey: LLMProvider.openCodeGo.keychainAccount), !key.isEmpty,
          let data = try? await load(LLMProvider.openCodeGo.keyCheckURL, provider: .openCodeGo, key: key) else { return nil }
    return OpenCodeGoUsage(data: data)
  }

  static func rememberLimits(_ models: [LLMCatalogModel], provider: LLMProvider) {
    var limits: [String: ModelReportedLimit] = [:]
    for model in models { limits[model.id] = model.limit }
    ListedModelLimits.save(limits, provider: provider)
  }

  private static func load(_ url: URL, provider: LLMProvider, key: String) async throws -> Data {
    let (data, response) = try await send(url, provider: provider, key: key)
    // Google and xAI answer a wrong key with 400 instead of 401.
    if (response as? HTTPURLResponse)?.statusCode == 400 { throw AIAnswerFailure.unauthorized }
    try CloudAIService.validate(response)
    return data
  }

  private static func send(_ url: URL, provider: LLMProvider, key: String) async throws -> (Data, URLResponse) {
    var request = URLRequest(url: url)
    request.timeoutInterval = 30
    if provider.usesAnthropicAPI {
      request.setValue(key, forHTTPHeaderField: "x-api-key")
      request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
      request.url = URL(string: url.absoluteString + "?limit=100")
    } else {
      request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    }
    provider.applyRequestHeaders(to: &request)
    let (data, response) = try await session.data(for: request)
    try CloudHTTPTransport.rejectRefusedRedirect(response)
    return (data, response)
  }
}
