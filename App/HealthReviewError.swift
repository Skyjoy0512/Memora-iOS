import Foundation

enum HealthReviewError: LocalizedError {
  case unavailable

  var errorDescription: String? {
    "ヘルスケアを読み取れません。実際のiPhoneで確認してください。"
  }
}
