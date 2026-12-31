import Foundation

/// Offline: no key, no provider and no network. The shapes come from the
/// providers' own documents as read on 2026-12-31.
@main enum AIConnectionChecks {
  nonisolated(unsafe) static var count = 0
  static func check(_ condition: Bool, _ message: String) {
    count += 1
    precondition(condition, message)
  }

  static func main() async throws {
    detector()
    try catalog()
    limits()
    plan()
    try reader()
    try await stream()
    requests()
    try goPlan()
    print("AIConnectionChecks: PASS; \(count) 項目")
  }

  static func detector() {
    let cases: [(String, AIKeyDetector.Match)] = [
      ("oc_sk_1a2b3c4d5e6f_abcdefgh", .known(.openCode)),
      ("sk-ant-api03-abcdefghijklmn", .known(.anthropic)),
      ("sk-or-v1-abcdefghijklmnop", .known(.openRouter)),
      ("sk-proj-abcdefghijklmnop", .known(.openAI)),
      ("AIzaSyA-abcdefghijklmnop", .known(.google)),
      ("AQ.Ab8RN6abcdefghijklmnop", .known(.google)),
      ("xai-abcdefghijklmnopqrst", .known(.xAI)),
      ("sk-0123456789abcdef0123456789abcdef", .ambiguous([.openAI, .deepSeek, .moonshot, .qwen])),
      ("0123456789abcdef0123456789abcdef", .unknown)
    ]
    for (key, expected) in cases { check(AIKeyDetector.match(key) == expected, "wrong company for \(key.prefix(8))") }
    check(AIKeyDetector.clean("  oc_sk_1a2b3c4d\n5e6f_abc \n") == "oc_sk_1a2b3c4d5e6f_abc", "line breaks stay")
    check(AIKeyDetector.clean("Bearer sk-proj-abc") == "sk-proj-abc", "the word Bearer stays")
    check(AIKeyDetector.clean("「sk-proj-abc」") == "sk-proj-abc", "quotation marks stay")
    check(!AIKeyDetector.looksLikeKey("sk-short"), "short text is a key")
    check(!AIKeyDetector.looksLikeKey("これはキーではない文章ですのでつなぎません"), "Japanese text is a key")
    check(!AIKeyDetector.looksLikeKey(String(repeating: "a", count: 513)), "a long note is a key")
  }

  static func json(_ value: Any) throws -> Data { try JSONSerialization.data(withJSONObject: value) }

  static func openCodeModel(_ id: String, name: String, input: Double, output: Double,
                            context: Int, limit: Int, type: String = "chat") -> [String: Any] {
    ["id": id, "object": "model", "owned_by": "opencode", "name": name, "type": type,
     "limit": ["context": context, "output": limit],
     "cost": ["text": ["input": ["price": input], "output": ["price": output]]]]
  }

  static func catalog() throws {
    let data = try json(["object": "list", "data": [
      openCodeModel("claude-sonnet-5-6", name: "Claude Sonnet 5.6", input: 2, output: 10, context: 1_000_000, limit: 128_000),
      openCodeModel("deepseek-v4.1-flash", name: "DeepSeek V4.1 Flash", input: 0.12, output: 0.48, context: 1_000_000, limit: 384_000),
      openCodeModel("deepseek-v4.1-flash-free", name: "Free", input: 0, output: 0, context: 200_000, limit: 32_000),
      openCodeModel("hidden", name: "Free without the suffix", input: 0, output: 0, context: 200_000, limit: 32_000),
      openCodeModel("text-embedding-3", name: "Embedding", input: 1, output: 1, context: 8_000, limit: 1),
      openCodeModel("seedream-5", name: "Picture", input: 1, output: 1, context: 8_000, limit: 1, type: "decision"),
      ["id": "plain-model", "object": "model", "owned_by": "opencode"]
    ]])
    let models = try LLMModelCatalog.models(from: data, provider: .openCode)
    check(models.map(\.id) == ["claude-sonnet-5-6", "deepseek-v4.1-flash", "plain-model"], "wrong OpenCode models")
    check(models[1].limit?.contextTokens == 1_000_000 && models[1].limit?.maxOutputTokens == 384_000, "limits are lost")
    check(models[2].limit == nil && models[2].name == "plain-model", "a bare entry invents data")
    check(LLMModelCatalog.recommended(for: .openCode, in: models)?.id == "deepseek-v4.1-flash", "wrong recommendation")
    check(LLMModelCatalog.recommended(for: .openCode, in: [models[0]])?.id == "claude-sonnet-5-6", "no fallback in the list")
    check(LLMModelCatalog.recommended(for: .openCode, in: [])?.id == "deepseek-v4.1-flash", "no fallback without a list")

    let google = try LLMModelCatalog.models(from: json(["data": [["id": "models/gemini-3.8-flash"]]]), provider: .google)
    check(google.map(\.id) == ["gemini-3.8-flash"], "the Google prefix stays")
    let router = try LLMModelCatalog.models(from: json(["data": [
      ["id": "a/b", "name": "B", "context_length": 200_000, "top_provider": ["max_completion_tokens": 64_000]]
    ]]), provider: .openRouter)
    check(router[0].limit?.contextTokens == 200_000 && router[0].limit?.maxOutputTokens == 64_000, "OpenRouter limits are lost")
    let split = try LLMModelCatalog.models(from: json(["data": [
      ["id": "c", "type": "chat", "limit": ["context": 1_000_000, "input": 272_000, "output": 128_000]]
    ]]), provider: .openCode)
    check(split[0].limit?.contextTokens == 400_000, "the input limit is ignored")
    check((try? LLMModelCatalog.models(from: json(["error": "x"]), provider: .openCode)) == nil, "an error is an empty list")
  }

  static func limits() {
    let suite = "memora.ai-connection-checks.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    ListedModelLimits.save(["m": ModelReportedLimit(contextTokens: 1_000_000, maxOutputTokens: 384_000)], provider: .openCode, defaults: defaults)
    ListedModelLimits.save(["n": ModelReportedLimit(contextTokens: 64_000, maxOutputTokens: 8_000)], provider: .openRouter, defaults: defaults)
    ListedModelLimits.save([:], provider: .openCode, defaults: defaults)
    let stored = ListedModelLimits.stored(defaults: defaults)
    check(stored["openCode:m"]?.contextTokens == 1_000_000 && stored["openRouter:n"] != nil, "one provider erased another")

    let previous = UserDefaults.standard.data(forKey: ListedModelLimits.defaultsKey)
    defer { UserDefaults.standard.set(previous, forKey: ListedModelLimits.defaultsKey) }
    let llm = LLMSelection(provider: .openCode, modelID: "deepseek-v4.1-flash")
    UserDefaults.standard.removeObject(forKey: ListedModelLimits.defaultsKey)
    check(ModelCapabilities.resolve(llm: llm, overrides: [:]).source == .conservative, "an unread list gives a size")
    ListedModelLimits.save([llm.modelID: ModelReportedLimit(contextTokens: 1_000_000, maxOutputTokens: 384_000)], provider: .openCode)
    let listed = ModelCapabilities.resolve(llm: llm, overrides: [:])
    check(listed.isVerified && listed.contextWindowTokens == 1_000_000 && listed.reviewURL != nil, "the listed size is not used")
    check(listed.maximumOutputTokens == 250_000 && listed.maximumRequestBytes == 4_000_000, "the envelope is unbounded")
    check(listed.supportsToolCalling, "actions are off")
    var custom = llm
    custom.endpoint = URL(string: "https://fixture.invalid/v1")!
    check(ModelCapabilities.resolve(llm: custom, overrides: [:]).source == .conservative, "a custom server borrows the size")
  }

  static let planModel = LLMSelection(provider: .openAI, modelID: "gpt-6.1-sol", displayName: "GPT-6.1 Sol",
    credentialAccount: LLMSelection.chatGPTPlanAccount, supportsToolCalling: false)

  static func plan() {
    check(planModel.isChatGPTPlan && !planModel.isBridge && !planModel.isMemoraIntelligence, "the sign-in is something else")
    check(planModel.modelLabel == "ChatGPT · GPT-6.1 Sol", "the label names a key")
    check(planModel.summaryDestination == "ChatGPT · api.openai.com", "the destination is unclear")
    check(CloudAICompany.selection(planModel) == .openAI, "the permission is for another company")
    let known = ModelCapabilities.resolve(llm: planModel, overrides: [:])
    check(known.contextWindowTokens == 128_000 && !known.supportsToolCalling, "the plan has another size")
    check(!LLMSelection(provider: .openAI, modelID: "gpt-6-sol").isChatGPTPlan, "a key is a sign-in")

    let kept: [(String, AIAnswerFailure)] = [
      ("subscription_sharing_usage_limit_exceeded", .chatGPTLimitReached),
      ("subscription_sharing_usage_unavailable", .providerUnavailable),
      ("subscription_sharing_user_not_eligible", .chatGPTSignInNeeded),
      ("subscription_sharing_unsupported_capability", .modelUnavailable)
    ]
    for (code, expected) in kept {
      let body = try? json(["error": ["code": code]])
      check(ChatGPTPlanProtocol.failure(status: 400, body: body ?? Data()) == expected, "wrong reason for \(code)")
    }
    check(ChatGPTPlanProtocol.failure(status: 429, body: Data()) == .chatGPTLimitReached, "429 is not the limit")
    check(ChatGPTPlanProtocol.failure(status: 401, body: Data("{\"detail\":\"x\"}".utf8)) == .chatGPTSignInNeeded, "401 is not the sign-in")
    check(ChatGPTPlanProtocol.failure(status: 503, body: Data()) == .providerUnavailable, "503 loses the sign-in")

    let body = (try? ChatGPTPlanProtocol.body(system: "S", user: "U", modelID: "m"))
      .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    check(Set(body.keys) == ["model", "instructions", "input", "store", "stream"], "a refused field is sent")
    check(body["store"] as? Bool == false && body["stream"] as? Bool == true, "the note is stored")
    let input = body["input"] as? [[String: Any]] ?? []
    check(input.count == 1 && input[0]["role"] as? String == "user", "a system item is sent")

    let models = (try? ChatGPTModelCatalog.models(from: json(["models": [
      ["slug": "gpt-6.1-sol", "display_name": "GPT-6.1 Sol", "visibility": "list"],
      ["slug": "internal", "display_name": "Internal", "visibility": "hide"],
      ["slug": "gpt-6-luna", "display_name": "", "visibility": "list"]
    ]]))) ?? []
    check(models.map(\.id) == ["gpt-6.1-sol", "gpt-6-luna"] && models[1].name == "gpt-6-luna", "wrong ChatGPT models")
  }

  static func reader() throws {
    func read(_ events: [String]) throws -> String {
      var reader = ChatGPTPlanProtocol.Reader()
      for event in events { try reader.consume(event) }
      return try reader.answer()
    }
    func reason(_ events: [String]) -> AIAnswerFailure? {
      do { _ = try read(events); return nil } catch { return error as? AIAnswerFailure }
    }
    let first = #"{"type":"response.output_text.delta","delta":"決まった"}"#
    let second = #"{"type":"response.output_text.delta","delta":"こと"}"#
    let done = #"{"type":"response.completed","response":{}}"#
    check(try read([#"{"type":"response.created"}"#, #"{"type":"response.reasoning_summary_text.delta","delta":"x"}"#, first, second, done]) == "決まったこと", "the text is wrong")
    check(reason([first, second]) == .connectionLost, "half an answer is saved")
    check(reason([done]) == .empty, "an empty answer is saved")
    check(reason([first, #"{"type":"response.failed","response":{"error":{"code":"subscription_sharing_usage_limit_exceeded"}}}"#]) == .chatGPTLimitReached, "the limit is hidden")
    check(reason([first, #"{"type":"response.incomplete","response":{"incomplete_details":{"reason":"max_output_tokens"}}}"#]) == .executionLimit, "a cut answer is saved")
    check(reason([#"{"type":"response.refusal.delta","delta":"no"}"#]) == .refused, "a refusal is an answer")
    check(reason([#"{"type":"error","code":"context_length_exceeded"}"#]) == .contextTooLarge, "the length is hidden")
  }

  struct Bytes: AsyncSequence, Sendable {
    var data: Data
    struct Iterator: AsyncIteratorProtocol {
      var data: Data
      var index = 0
      mutating func next() async -> UInt8? {
        guard index < data.count else { return nil }
        defer { index += 1 }
        return data[index]
      }
    }
    func makeAsyncIterator() -> Iterator { Iterator(data: data) }
  }

  @MainActor final class Log { var texts: [String] = [] }

  static func stream() async throws {
    let wire = "event: response.output_text.delta\ndata: {\"type\":\"response.output_text.delta\",\"delta\":\"前半\"}\n\n"
      + "data: {\"type\":\"response.output_text.delta\",\"delta\":\"後半\"}\n\n"
      + "data: {\"type\":\"response.completed\",\"response\":{}}\n\n"
    let log = await Log()
    let answer = try await ChatGPTPlanRunner.read(Bytes(data: Data(wire.utf8)), onText: { log.texts.append($0) })
    let texts = await log.texts
    check(answer == "前半後半" && texts.last == "前半後半" && texts.first == "前半", "the screen gets other text")
    do {
      _ = try await ChatGPTPlanRunner.read(Bytes(data: Data(wire.utf8.prefix(90))))
      check(false, "a broken stream is an answer")
    } catch { check(true, "") }
  }

  static func goPlan() throws {
    let go = LLMProvider.openCodeGo
    check(go.baseURL.absoluteString == "https://opencode.ai/inference/go/openai/v1", "Go spends the balance")
    check(go.modelListURL.absoluteString == "https://opencode.ai/inference/go/v1/models", "wrong Go list")
    check(go.keyCheckURL.absoluteString == "https://opencode.ai/inference/go/v1/usage", "wrong Go check")
    check(go.keychainAccount != LLMProvider.openCode.keychainAccount, "one key replaces the other")
    check(CloudAICompany.llm(go) == .openCode && CloudAICompany.llm(.openCode) == .openCode, "one company asks twice")
    var request = URLRequest(url: go.baseURL)
    go.applyRequestHeaders(to: &request)
    check(request.value(forHTTPHeaderField: "x-opencode-session")?.hasPrefix("ses_") == true, "Go refuses this request")
    check(request.value(forHTTPHeaderField: "User-Agent") == "Memora/1.0", "the app hides its name")

    var learns = openCodeModel("beam", name: "Beam", input: 1, output: 1, context: 200_000, limit: 32_000)
    learns["go"] = ["training": true]
    var keeps = openCodeModel("glm-5.3", name: "GLM 5.3", input: 1, output: 2, context: 200_000, limit: 32_000)
    keeps["go"] = ["training": false, "zdr": true]
    let paid = openCodeModel("beam-contributor", name: "Beam", input: 1, output: 1, context: 200_000, limit: 32_000)
    let models = try LLMModelCatalog.models(from: json(["data": [learns, paid, keeps]]), provider: go)
    check(models.map(\.id) == ["glm-5.3"], "a model that learns from meetings is offered")
    check(LLMModelCatalog.recommended(for: go, in: models)?.id == "glm-5.3", "DeepSeek is chosen where it is blocked")

    func usage(_ rolling: Int, _ weekly: Int, _ monthly: Int, spent: String? = nil) throws -> OpenCodeGoUsage? {
      func meter(_ name: String, _ percent: Int) -> [String: Any] {
        ["status": spent == name ? "rate-limited" : "ok", "percent": percent, "resetsAt": "2027-01-01T00:00:00.000Z"]
      }
      return OpenCodeGoUsage(data: try json(["usage": [
        "rolling": meter("rolling", rolling), "weekly": meter("weekly", weekly), "monthly": meter("monthly", monthly)
      ]]))
    }
    check(try usage(30, 70, 50)?.summary == "今週の残り 30%", "the nearest limit is hidden")
    check(try usage(0, 0, 0)?.summary == "今月の残り 100%", "a new plan looks used")
    check(try usage(99, 10, 10, spent: "rolling")?.summary == "5時間の分を使い切りました", "a used-up limit is hidden")
    check(OpenCodeGoUsage(data: Data("{}".utf8)) == nil, "a missing answer is zero")
  }

  static func requests() {
    var request = URLRequest(url: LLMProvider.openCode.baseURL.appendingPathComponent("chat/completions"))
    check(request.url?.absoluteString == "https://opencode.ai/inference/openai/v1/chat/completions", "wrong OpenCode address")
    LLMProvider.openCode.applyRequestHeaders(to: &request)
    let session = request.value(forHTTPHeaderField: "x-opencode-session") ?? ""
    check(session.hasPrefix("ses_") && session.count == 36, "no session")
    check(request.value(forHTTPHeaderField: "User-Agent")?.contains("Memora") == true, "the app hides its name")
    var other = URLRequest(url: LLMProvider.openAI.baseURL)
    LLMProvider.openAI.applyRequestHeaders(to: &other)
    check(other.value(forHTTPHeaderField: "x-opencode-session") == nil && other.value(forHTTPHeaderField: "X-Title") == nil, "another company gets the headers")
    check(LLMProvider.openCode.keyCheckURL.absoluteString == "https://opencode.ai/console/api/v1/models", "the public list checks the key")
    check(LLMProvider.openRouter.keyCheckURL.absoluteString == "https://openrouter.ai/api/v1/key", "the public list checks the key")
    check(LLMProvider.deepSeek.keyCheckURL.absoluteString == "https://api.deepseek.com/models", "wrong DeepSeek list")
  }
}
