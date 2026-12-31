import Foundation

/// Hands out the token for a ChatGPT sign-in, renewing it when it is about to
/// run out. A renewal replaces the old one, so two summaries starting at the
/// same moment must share a single renewal instead of cancelling each other.
@MainActor
enum ChatGPTPlanAccess {
  private static var renewal: Task<Bool, Never>?

  static var isReady: Bool { FeatureFlags.isChatGPTSignInEnabled && ChatGPTCredentialStore.hasPlanUsage() }

  static func accessToken() async throws -> String {
    guard isReady else { throw AIAnswerFailure.chatGPTSignInNeeded }
    let task: Task<Bool, Never>
    if let renewal {
      task = renewal
    } else {
      task = Task { await ChatGPTSignInCoordinator().refreshIfNeeded() }
      renewal = task
    }
    let isValid = await task.value
    if renewal == task { renewal = nil }
    try Task.checkCancellation()
    guard let connection = ChatGPTCredentialStore.load(), isValid || connection.expiresAt > .now else {
      throw AIAnswerFailure.chatGPTSignInNeeded
    }
    return connection.accessToken
  }
}
