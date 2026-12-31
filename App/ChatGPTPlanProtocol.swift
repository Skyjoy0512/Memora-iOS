import Foundation

/// The request and answer shapes for writing with a ChatGPT sign-in. Kept
/// apart from the connection, so every event and refusal is checked offline.
enum ChatGPTPlanProtocol {
  static let url = URL(string: "https://api.openai.com/v1/responses")!

  /// The sign-in route refuses most optional fields, so only the ones it asks
  /// for are sent. `store: false` also keeps the note out of OpenAI's history.
  static func body(system: String, user: String, modelID: String) throws -> Data {
    try JSONSerialization.data(withJSONObject: [
      "model": modelID,
      "instructions": system,
      "input": [["role": "user", "content": user]],
      "store": false,
      "stream": true
    ] as [String: Any])
  }

  static func failure(status: Int, body: Data) -> AIAnswerFailure {
    let error = ((try? JSONSerialization.jsonObject(with: body)) as? [String: Any])?["error"] as? [String: Any]
    if let failure = failure(code: error?["code"] as? String) { return failure }
    switch status {
    case 401, 403: return .chatGPTSignInNeeded
    case 404: return .modelUnavailable
    case 408, 504: return .providerTimedOut
    case 429: return .chatGPTLimitReached
    case 502, 503: return .providerUnavailable
    default: return .server
    }
  }

  static func failure(code: String?) -> AIAnswerFailure? {
    switch code {
    case "subscription_sharing_usage_limit_exceeded":
      .chatGPTLimitReached
    case "subscription_sharing_usage_unavailable", "subscription_sharing_user_unavailable":
      .providerUnavailable
    case "subscription_sharing_user_not_eligible", "subscription_sharing_invalid_user",
         "chatpass_v2_scope_not_authorized", "chatpass_v2_invalid_authorization_context":
      .chatGPTSignInNeeded
    case "subscription_sharing_unsupported_capability", "model_not_found":
      .modelUnavailable
    case "context_length_exceeded":
      .contextTooLarge
    default:
      nil
    }
  }

  /// Collects the answer. Only `response.completed` means the text is whole: a
  /// stream that simply stops is never saved as a finished summary.
  struct Reader {
    private(set) var text = ""
    private(set) var isFinished = false
    private(set) var isThinking = false
    private var bytes = 0

    mutating func consume(_ payload: String) throws {
      bytes += payload.utf8.count
      guard bytes <= CloudStreamAccumulator.maximumSummaryWireBytes else { throw AIAnswerFailure.executionLimit }
      if payload == "[DONE]" { return }
      guard let data = payload.data(using: .utf8),
            let event = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = event["type"] as? String else { throw AIAnswerFailure.server }
      switch type {
      case "response.output_text.delta":
        guard let piece = event["delta"] as? String else { throw AIAnswerFailure.server }
        guard text.utf8.count + piece.utf8.count <= CloudStreamAccumulator.maximumRetainedTextBytes else {
          throw AIAnswerFailure.executionLimit
        }
        text.append(piece)
      case "response.refusal.delta", "response.refusal.done":
        throw AIAnswerFailure.refused
      case "response.completed":
        isFinished = true
      case "response.failed":
        let error = (event["response"] as? [String: Any])?["error"] as? [String: Any]
        throw ChatGPTPlanProtocol.failure(code: error?["code"] as? String) ?? AIAnswerFailure.server
      case "response.incomplete":
        let response = event["response"] as? [String: Any]
        let reason = (response?["incomplete_details"] as? [String: Any])?["reason"] as? String
        throw reason == "content_filter" ? AIAnswerFailure.refused : AIAnswerFailure.executionLimit
      case "error":
        let nested = event["error"] as? [String: Any]
        let code = event["code"] as? String ?? nested?["code"] as? String
        throw ChatGPTPlanProtocol.failure(code: code) ?? AIAnswerFailure.server
      default:
        if type.hasPrefix("response.reasoning") { isThinking = true }
      }
    }

    func answer() throws -> String {
      guard isFinished else { throw AIAnswerFailure.connectionLost }
      let answer = text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !answer.isEmpty else { throw AIAnswerFailure.empty }
      return answer
    }
  }
}
