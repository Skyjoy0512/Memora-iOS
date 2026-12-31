import Foundation

/// One model from a provider's own list, with what the list says about it.
struct LLMCatalogModel: Hashable, Sendable {
  var id: String
  var name: String
  var limit: ModelReportedLimit?
}

/// Reads a provider's model list. Kept apart from the request, so the shapes
/// of the lists are checked without a key.
enum LLMModelCatalog {
  /// Ids that are not chat models (embeddings, speech, images, moderation),
  /// which the chat endpoint would refuse.
  private static let excludedFragments = [
    "embed", "tts", "whisper", "transcribe", "dall-e", "image", "moderation",
    "audio", "realtime", "speech", "search", "rerank", "ocr", "babbage", "davinci"
  ]

  static func models(from data: Data, provider: LLMProvider) throws -> [LLMCatalogModel] {
    guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let entries = object["data"] as? [[String: Any]] else { throw AIAnswerFailure.server }
    var seen: Set<String> = []
    return entries.compactMap { entry in
      guard let raw = entry["id"] as? String else { return nil }
      // Gemini lists its models as "models/<id>" but is called with the bare id.
      let id = raw.hasPrefix("models/") ? String(raw.dropFirst("models/".count)) : raw
      let lowered = id.lowercased()
      guard !id.isEmpty, !excludedFragments.contains(where: { lowered.contains($0) }) else { return nil }
      if provider.isOpenCode, !isUsableOpenCodeModel(entry, id: lowered) { return nil }
      guard seen.insert(id).inserted else { return nil }
      let name = (entry["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? id
      return LLMCatalogModel(id: id, name: name, limit: limit(from: entry))
    }
  }

  /// The first suggested model the key can call, so the person never has to
  /// know an id. With none of them listed, the first one in the list.
  static func recommended(for provider: LLMProvider, in models: [LLMCatalogModel]) -> LLMModelOption? {
    guard !models.isEmpty else { return provider.suggestedModels.first }
    let listed = Set(models.map(\.id))
    if let suggested = provider.suggestedModels.first(where: { listed.contains($0.id) }) { return suggested }
    return models.first.map { LLMModelOption(id: $0.id, name: $0.name) }
  }

  /// OpenCode refuses its free models to every other app, so listing them
  /// would only offer something that fails.
  private static func isUsableOpenCodeModel(_ entry: [String: Any], id: String) -> Bool {
    if let type = entry["type"] as? String, type != "chat" { return false }
    if id.hasSuffix("-free") { return false }
    // Some Go models are free in exchange for learning from what is sent. A
    // meeting must never pay for a summary that way.
    if ((entry["go"] as? [String: Any])?["training"] as? Bool) == true || id.contains("contributor") { return false }
    guard let text = (entry["cost"] as? [String: Any])?["text"] as? [String: Any],
          let input = number((text["input"] as? [String: Any])?["price"]),
          let output = number((text["output"] as? [String: Any])?["price"]) else { return true }
    return input > 0 || output > 0
  }

  private static func limit(from entry: [String: Any]) -> ModelReportedLimit? {
    let limit = entry["limit"] as? [String: Any]
    let provider = entry["top_provider"] as? [String: Any]
    guard var context = integer(limit?["context"]) ?? integer(entry["context_length"]) else { return nil }
    let output = integer(limit?["output"]) ?? integer(provider?["max_completion_tokens"])
    // Some models take less input than their whole window.
    if let input = integer(limit?["input"]), input > 0 { context = min(context, input + (output ?? 0)) }
    return ModelReportedLimit(contextTokens: context, maxOutputTokens: output)
  }

  private static func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
  private static func integer(_ value: Any?) -> Int? {
    guard let value = number(value), value > 0, value <= 16_000_000 else { return nil }
    return Int(value)
  }
}
