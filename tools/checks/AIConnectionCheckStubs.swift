import Foundation

/// The sign-in and the key path need the keychain and a provider. This check
/// covers what is sent and what is read, so both are replaced here.
enum ChatGPTPlanAccess {
  static func accessToken() async throws -> String { throw AIAnswerFailure.chatGPTSignInNeeded }
}

enum CloudAIService {
  static func failure(for error: URLError) -> AIAnswerFailure { .network }
}
