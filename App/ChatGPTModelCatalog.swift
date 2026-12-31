import Foundation

/// The models a signed-in ChatGPT account offers to other apps.
enum ChatGPTModelCatalog {
  static let url = URL(string: "https://api.openai.com/v1/models")!

  /// Keeps the order the service gives, which puts the one it suggests first.
  static func models(from data: Data) throws -> [LLMModelOption] {
    guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let entries = object["models"] as? [[String: Any]] else { throw AIAnswerFailure.server }
    var seen: Set<String> = []
    return entries.compactMap { entry in
      guard entry["visibility"] as? String == "list",
            let slug = entry["slug"] as? String, !slug.isEmpty, seen.insert(slug).inserted else { return nil }
      let name = (entry["display_name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? slug
      return LLMModelOption(id: slug, name: name)
    }
  }

  static func fetch(accessToken: String) async throws -> [LLMModelOption] {
    var request = URLRequest(url: url)
    request.timeoutInterval = 30
    request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    let session = CloudHTTPTransport.hardenedSession()
    defer { session.finishTasksAndInvalidate() }
    let (data, response) = try await session.data(for: request)
    try CloudHTTPTransport.rejectRefusedRedirect(response)
    guard let http = response as? HTTPURLResponse else { throw AIAnswerFailure.network }
    guard (200..<300).contains(http.statusCode) else {
      throw ChatGPTPlanProtocol.failure(status: http.statusCode, body: data)
    }
    return try models(from: data)
  }
}
