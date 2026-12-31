import Foundation

/// Fixture stub for host checks that compile CloudAIService without the Bridge
/// job client. Production builds compile App/BridgeJobRunner.swift instead.
enum BridgeJobRunner {
  static func run(system: String, user: String, llm: LLMSelection, key: String,
                  operationID: String? = nil,
                  authorize: (@MainActor () -> Bool)? = nil,
                  onActivity: (@MainActor () -> Void)? = nil,
                  onProgress: (@MainActor (Int) -> Void)? = nil,
                  onText: (@MainActor (String) -> Void)? = nil) async -> AIAnswerResult {
    .failure(.network)
  }
}

/// The ChatGPT sign-in needs the browser and the account's own tokens, which a
/// host check never has. ChatGPTPlanChecks covers its shapes on their own.
enum ChatGPTPlanRunner {
  static func run(system: String, user: String, llm: LLMSelection,
                  sessionConfiguration: URLSessionConfiguration = .ephemeral,
                  admission: SummaryRequestAdmission = .shared,
                  authorize: (@MainActor () -> Bool)? = nil,
                  onActivity: (@MainActor () -> Void)? = nil,
                  onProgress: (@MainActor (Int) -> Void)? = nil,
                  onText: (@MainActor (String) -> Void)? = nil) async -> AIAnswerResult {
    .failure(.network)
  }
}
