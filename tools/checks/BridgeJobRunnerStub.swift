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
