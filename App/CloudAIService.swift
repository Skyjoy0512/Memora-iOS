import Foundation

/// Asks a provider's API for an answer using the person's own key.
enum CloudAIService {
  static func answer(
    question: String,
    scopeLabel: String,
    context: String,
    history: String,
    llm: LLMSelection,
    entry: CloudAIEntry = .askAI,
    operationID: String? = nil,
    onText: (@MainActor (String) -> Void)? = nil,
    authorize: (@MainActor () -> Bool)? = nil
  ) async -> AIAnswerResult {
    let system = """
    \(AIAnswerPrompt.grounding)
    記録をもとにした文の末尾には、その記録の番号を【資料1】の形で付けます。与えられた番号だけを使い、記録にない内容には付けません。

    \(ReadabilityGuide.rules)
    \(JSONRenderPrompt.instructions)
    この会話は読み取り専用。生成UIから記録やタスクを変更しない。入力欄やタブなど回答内の操作だけに使う。
    """
    let user = AIAnswerPrompt.text(
      question: question,
      scopeLabel: scopeLabel,
      context: context,
      history: history
    )
    if let onText {
      return await streamedAnswer(system: system, user: user, llm: llm, entry: entry, operationID: operationID,
        onText: onText, authorize: authorize)
    }
    return await complete(system: system, user: user, llm: llm, entry: entry, operationID: operationID, authorize: authorize)
  }

  /// Every cloud request asks here before contacting a provider. On-device
  /// engines never enter CloudAIService, so they never show this sheet.
  private static func consentFailure(llm: LLMSelection, entry: CloudAIEntry) async -> AIAnswerFailure? {
    guard !llm.isBridge else { return nil }
    return await CloudAIConsentGate.ensureConsent(entry: entry, selection: llm) ? nil : .consentDenied
  }

  private static func missingCredential(_ llm: LLMSelection) -> AIAnswerFailure {
    if llm.isMemoraIntelligence { return .serviceNotConnected }
    return llm.isChatGPTPlan ? .chatGPTSignInNeeded : .missingKey
  }

  /// Signing out of ChatGPT or taking back the permission stops a request that
  /// has not left yet, the same as removing an API key does.
  private static func planAuthorization(_ llm: LLMSelection,
                                        _ authorize: (@MainActor () -> Bool)?) -> @MainActor () -> Bool {
    { KeychainStore.has(llm.keychainAccount) && CloudAIConsentGate.isGranted(selection: llm) && (authorize?() ?? true) }
  }

  @MainActor
  private static func streamedAnswer(system: String, user: String, llm: LLMSelection, entry: CloudAIEntry,
                                     operationID: String?,
                                     onText: @escaping @MainActor (String) -> Void, authorize: (@MainActor () -> Bool)?) async -> AIAnswerResult {
    guard let key = KeychainStore.string(forKey: llm.keychainAccount), !key.isEmpty else {
      return .failure(missingCredential(llm))
    }
    guard !llm.modelID.isEmpty else { return .failure(.modelUnavailable) }
    if llm.isBridge {
      return await BridgeJobRunner.run(system: system, user: user, llm: llm, key: key,
        operationID: operationID, authorize: authorize, onText: onText)
    }
    if let denied = await consentFailure(llm: llm, entry: entry) { return .failure(denied) }
    if llm.isChatGPTPlan {
      return await ChatGPTPlanRunner.run(system: system, user: user, llm: llm, authorize: planAuthorization(llm, authorize),
        onText: onText)
    }
    let anthropicAPI = llm.provider.usesAnthropicAPI
    do {
      let messages = anthropicAPI ? [["role": "user", "content": user]] :
        [["role": "system", "content": system], ["role": "user", "content": user]]
      let request = try streamingRequest(system: system, messages: messages, llm: llm, key: key)
      let response = try await CloudTurnStreaming.response(for: request, provider: anthropicAPI ? .anthropic : .chatCompletions, onText: onText,
        authorize: { KeychainStore.string(forKey: llm.keychainAccount) == key && CloudAIConsentGate.isGranted(selection: llm) && (authorize?() ?? true) })
      let part = try CloudSummaryResponse(response, provider: anthropicAPI ? .anthropic : .chatCompletions)
      guard !part.wasCutOff else { throw AIAnswerFailure.executionLimit }
      return .answer(part.text.trimmingCharacters(in: .whitespacesAndNewlines))
    } catch let reason as AIAnswerFailure { return .failure(reason) }
    catch is CancellationError { return .failure(.cancelled) }
    catch let error as URLError { return .failure(failure(for: error)) }
    catch { return .failure(.network) }
  }

  /// Sends one system and user prompt to the chosen provider. Ask AI and the
  /// summarizer share it, each with its own instructions.
  static func complete(system: String, user: String, llm: LLMSelection, entry: CloudAIEntry = .askAI,
    maximumOutputTokens: Int? = nil,
    sessionConfiguration: URLSessionConfiguration = .ephemeral, admission: SummaryRequestAdmission = .shared,
    operationID: String? = nil,
    authorize: (@MainActor () -> Bool)? = nil) async -> AIAnswerResult {
    guard let key = KeychainStore.string(forKey: llm.keychainAccount), !key.isEmpty else {
      return .failure(missingCredential(llm))
    }
    guard !llm.modelID.isEmpty else { return .failure(.modelUnavailable) }
    if llm.isBridge {
      return await BridgeJobRunner.run(system: system, user: user, llm: llm, key: key,
        operationID: operationID, authorize: authorize)
    }
    if let denied = await consentFailure(llm: llm, entry: entry) { return .failure(denied) }
    if llm.isChatGPTPlan {
      return await ChatGPTPlanRunner.run(system: system, user: user, llm: llm,
        sessionConfiguration: sessionConfiguration, admission: admission, authorize: planAuthorization(llm, authorize))
    }

    do {
      let text = if llm.provider.usesAnthropicAPI {
        try await anthropic(system: system, user: user, llm: llm, key: key, maximumOutputTokens: maximumOutputTokens, sessionConfiguration: sessionConfiguration, admission: admission, authorize: authorize)
      } else {
        try await chatCompletions(system: system, user: user, llm: llm, key: key, maximumOutputTokens: maximumOutputTokens, sessionConfiguration: sessionConfiguration, admission: admission, authorize: authorize)
      }
      return .answer(text)
    } catch let failure as AIAnswerFailure {
      return .failure(failure)
    } catch is CancellationError {
      return .failure(.cancelled)
    } catch let error as URLError {
      SummaryDiagnostics.current?.record(.failed, code: error.errorCode)
      return .failure(failure(for: error))
    } catch {
      return .failure(.network)
    }
  }

  static func failure(for error: URLError) -> AIAnswerFailure {
    switch error.code {
    case .cancelled: .cancelled
    case .timedOut: .timedOut
    case .networkConnectionLost: .connectionLost
    default: .network
    }
  }

  /// A transport EOF is not a completed summary. Continue only an explicitly
  /// length-limited, terminated text response, never a disconnected request.
  static func completeStreaming(
    system: String,
    user: String,
    llm: LLMSelection,
    entry: CloudAIEntry = .summary,
    sessionConfiguration: URLSessionConfiguration = .ephemeral,
    admission: SummaryRequestAdmission = .shared,
    transport: CloudHTTPTransport? = nil,
    processingMode: SummaryProcessingMode = .balanced,
    operationID: String? = nil,
    authorize: (@MainActor () -> Bool)? = nil,
    onActivity: (@MainActor () -> Void)? = nil,
    onText: (@MainActor (String) -> Void)? = nil,
    onProgress: @escaping @MainActor (Int) -> Void
  ) async -> AIAnswerResult {
    guard let key = KeychainStore.string(forKey: llm.keychainAccount), !key.isEmpty else {
      return .failure(missingCredential(llm))
    }
    guard !llm.modelID.isEmpty else { return .failure(.modelUnavailable) }
    if llm.isBridge {
      return await BridgeJobRunner.run(system: system, user: user, llm: llm, key: key,
        operationID: operationID, authorize: authorize, onActivity: onActivity,
        onProgress: onProgress, onText: onText)
    }
    if let denied = await consentFailure(llm: llm, entry: entry) { return .failure(denied) }
    if llm.isChatGPTPlan {
      return await ChatGPTPlanRunner.run(system: system, user: user, llm: llm,
        sessionConfiguration: sessionConfiguration, admission: admission, authorize: planAuthorization(llm, authorize),
        onActivity: onActivity, onProgress: onProgress, onText: onText)
    }

    let endpoint = llm.baseURL.appendingPathComponent(llm.provider.usesAnthropicAPI ? "messages" : "chat/completions")
    let receiver = transport ?? CloudHTTPTransport(endpoint: endpoint, configuration: sessionConfiguration,
      summaryConcurrency: SummaryGenerationPolicy.parallelParts(processingMode, llm: llm), admission: admission,
      requestsPerMinute: ModelCapabilityRegistry.capabilities(for: llm).requestsPerMinute,
      tokensPerMinute: ModelCapabilityRegistry.capabilities(for: llm).tokensPerMinute)
    defer { if transport == nil { receiver.invalidate() } }
    let anthropicAPI = llm.provider.usesAnthropicAPI
    let provider: CloudStreamAccumulator.Provider = anthropicAPI ? .anthropic : .chatCompletions
    var messages = anthropicAPI ? [["role": "user", "content": user]] :
      [["role": "system", "content": system], ["role": "user", "content": user]]
    // Preserve the old request ceilings: no new automatic Anthropic charges.
    let requestLimit = anthropicAPI ? 1 : maxContinuations
    var answer = ""
    do {
      for attempt in 0..<requestLimit {
        try Task.checkCancellation()
        if let authorize, !(await authorize()) { throw AIAnswerFailure.cancelled }
        try Task.checkCancellation()
        let alreadyWritten = answer.count
        let request = try streamingRequest(system: system, messages: messages, llm: llm, key: key, processingMode: processingMode)
        var attemptText = ""
        let response = try await SummaryDiagnostics.$isContinuation.withValue(attempt > 0) {
          try await CloudTurnStreaming.response(for: request, provider: provider,
            onText: { @MainActor text in
              // CloudTurnStreamReader publishes the accumulated text, not a
              // delta. Replace the attempt snapshot so repeated publications
              // do not duplicate the answer or inflate the progress count.
              attemptText = text
              onText?(answer + attemptText)
              onProgress(alreadyWritten + attemptText.count)
            },
            sessionConfiguration: sessionConfiguration, transport: receiver, onActivity: onActivity,
            responseKind: .textCompletion, encoding: .streamAlreadyConfigured, authorize: authorize)
        }
        try Task.checkCancellation()
        let part = try CloudSummaryResponse(response, provider: provider)
        answer += part.text
        // Also publish short/JSON responses, so access-change cancellation runs
        // before another billable continuation could be submitted.
        await onText?(answer)
        await onProgress(answer.count)
        try Task.checkCancellation()
        guard part.wasCutOff else { return .answer(answer.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard attempt + 1 < requestLimit else { throw AIAnswerFailure.executionLimit }
        messages.append(["role": "assistant", "content": part.text])
        messages.append(["role": "user", "content": "出力が途中で切れました。直前の出力の続きから、重複させずにそのまま書き続けてください。"])
      }
      return .failure(.executionLimit)
    } catch let failure as AIAnswerFailure {
      return .failure(failure)
    } catch is CancellationError {
      return .failure(.cancelled)
    } catch let error as URLError {
      SummaryDiagnostics.current?.record(.failed, code: error.errorCode)
      return .failure(failure(for: error))
    } catch {
      return .failure(.network)
    }
  }

  private static let maxContinuations = 4

  private static func streamingRequest(
    system: String,
    messages: [[String: String]],
    llm: LLMSelection,
    key: String,
    processingMode: SummaryProcessingMode = .balanced
  ) throws -> URLRequest {
    let anthropicAPI = llm.provider.usesAnthropicAPI
    var request = URLRequest(url: anthropicAPI ? llm.baseURL.appendingPathComponent("messages") : llm.baseURL.appendingPathComponent("chat/completions"))
    request.httpMethod = "POST"
    // The gap allowed between two pieces of the stream, not the whole answer.
    // Reasoning models can think quietly for a while before the first word.
    request.timeoutInterval = 300
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    var body: [String: Any] = ["model": llm.modelID, "messages": messages, "stream": true]
    if anthropicAPI {
      request.setValue(key, forHTTPHeaderField: "x-api-key")
      request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
      body["system"] = system
      body["max_tokens"] = 16_000
    } else {
      request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
      llm.provider.applyRequestHeaders(to: &request)
    }
    SummaryGenerationPolicy.apply(processingMode, llm: llm, to: &body)
    AgentGenerationPolicy.resolve(provider: llm.provider, modelID: llm.modelID,
      hasCustomEndpoint: llm.endpoint != nil || llm.isMemoraIntelligence)?.applyStreamingUsage(to: &body, isStreaming: true)
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    return request
  }

  /// The OpenAI chat-completions shape, which every non-Anthropic provider here
  /// accepts. Output caps are opt-in for bounded research; unsupported providers
  /// fail without a second chargeable request. Summary defaults remain unchanged.
  private static func chatCompletions(
    system: String,
    user: String,
    llm: LLMSelection,
    key: String,
    maximumOutputTokens: Int? = nil, sessionConfiguration: URLSessionConfiguration,
    admission: SummaryRequestAdmission, authorize: (@MainActor () -> Bool)?
  ) async throws -> String {
    var request = URLRequest(url: llm.baseURL.appendingPathComponent("chat/completions"))
    request.httpMethod = "POST"
    request.timeoutInterval = 180
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    llm.provider.applyRequestHeaders(to: &request)
    var body: [String: Any] = [
      "model": llm.modelID,
      "messages": [
        ["role": "system", "content": system],
        ["role": "user", "content": user]
      ]
    ]
    if let cap = maximumOutputTokens {
      guard (1...16_000).contains(cap) else { throw AIAnswerFailure.executionLimit }
      body[llm.provider == .openAI ? "max_completion_tokens" : "max_tokens"] = cap
    }
    request.httpBody = try JSONSerialization.data(withJSONObject: body)

    let receiver = CloudHTTPTransport(endpoint: request.url!, configuration: sessionConfiguration, admission: admission)
    defer { receiver.invalidate() }
    let (data, response) = try await receiver.data(for: request) {
      KeychainStore.string(forKey: llm.keychainAccount) == key && CloudAIConsentGate.isGranted(selection: llm) && (authorize?() ?? true)
    }
    try validate(response)
    return try completedText(data, provider: .chatCompletions)
  }

  private static func anthropic(system: String, user: String, llm: LLMSelection, key: String, maximumOutputTokens: Int? = nil,
    sessionConfiguration: URLSessionConfiguration, admission: SummaryRequestAdmission,
    authorize: (@MainActor () -> Bool)?) async throws -> String {
    var request = URLRequest(url: llm.baseURL.appendingPathComponent("messages"))
    request.httpMethod = "POST"
    request.timeoutInterval = 300
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(key, forHTTPHeaderField: "x-api-key")
    request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

    let body: [String: Any] = [
      "model": llm.modelID,
      // Current models think before answering, and thinking counts against
      // this cap, so a small cap cut summaries off mid-sentence.
      "max_tokens": maximumOutputTokens ?? 16_000,
      "system": system,
      "messages": [["role": "user", "content": user]]
    ]
    request.httpBody = try JSONSerialization.data(withJSONObject: body)

    let receiver = CloudHTTPTransport(endpoint: request.url!, configuration: sessionConfiguration, admission: admission)
    defer { receiver.invalidate() }
    let (data, response) = try await receiver.data(for: request) {
      KeychainStore.string(forKey: llm.keychainAccount) == key && CloudAIConsentGate.isGranted(selection: llm) && (authorize?() ?? true)
    }
    try validate(response)
    return try completedText(data, provider: .anthropic)
  }

  static func completedText(_ data: Data, provider: CloudStreamAccumulator.Provider) throws -> String {
    guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AIAnswerFailure.server }
    let result = try CloudSummaryResponse(object, provider: provider)
    guard !result.wasCutOff else { throw AIAnswerFailure.executionLimit }
    return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Turns the provider's status into the reason it failed, so a wrong key, a
  /// model that no longer exists, and a busy API are not reported alike.
  static func validate(_ response: URLResponse) throws {
    guard let http = response as? HTTPURLResponse else { throw AIAnswerFailure.network }
    MemoraCreditMeter.observe(response)
    switch http.statusCode {
    case 200..<300:
      return
    case 401, 403:
      throw AIAnswerFailure.unauthorized
    case 404:
      throw AIAnswerFailure.modelUnavailable
    case 402:
      throw AIAnswerFailure.outOfCredits
    case 429:
      throw AIAnswerFailure.rateLimited
    case 408, 504:
      throw AIAnswerFailure.providerTimedOut
    case 502, 503:
      throw AIAnswerFailure.providerUnavailable
    default:
      throw AIAnswerFailure.server
    }
  }
}
