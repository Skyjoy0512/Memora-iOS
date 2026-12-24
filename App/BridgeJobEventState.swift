import Foundation

/// Parses the Bridge Job API SSE lines. Text events are full accumulated
/// snapshots, so the newest snapshot replaces the previous one. A stream that
/// ends without a terminal `done` event reports no status, which tells the
/// caller to keep polling the same job.
struct BridgeJobEventState {
  enum Update: Equatable {
    case none
    case activity
    case text(String)
    case done
  }

  private(set) var latestText = ""
  private(set) var resultText: String?
  private(set) var doneStatus: String?
  private(set) var errorMessage: String?
  private(set) var publishedText: String?

  mutating func consume(line: String) -> Update {
    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return .none }
    if trimmed.hasPrefix(":") { return .activity }
    guard trimmed.hasPrefix("data:") else { return .none }
    let payload = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
    if payload == "[DONE]" { return .none }
    guard let data = payload.data(using: .utf8),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let type = object["type"] as? String else { return .none }
    switch type {
    case "text":
      guard let text = object["text"] as? String else { return .activity }
      guard text != latestText else { return .activity }
      latestText = text
      guard publishedText != text else { return .activity }
      publishedText = text
      return .text(text)
    case "result":
      if let text = object["text"] as? String {
        resultText = text
        latestText = text
      }
      return .activity
    case "error":
      if let error = object["error"] as? String { errorMessage = error }
      return .activity
    case "done":
      if let status = object["status"] as? String { doneStatus = status }
      return .done
    case "status":
      return .activity
    default:
      return .none
    }
  }
}
