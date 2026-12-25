import Foundation

struct FixtureBridgeModelLimit {
  var maxRequestBytes: Int?
}

/// Host check surface of the app's BridgeStore. Only the limit forwarding used
/// by BridgeJobRunner is needed; no keychain, defaults or network state.
@MainActor
final class BridgeStore {
  static let shared = BridgeStore()
  func modelLimit(for llm: LLMSelection) -> FixtureBridgeModelLimit? { nil }
}

// The production runner references BridgeError from the large BridgeStore file.
// This fixture keeps the same cases and messages needed by the HTTP client and
// runner host check without touching user defaults or app state.
enum BridgeError: LocalizedError {
  case invalidURL
  case insecureURL
  case missingFingerprint
  case invalidCode
  case keychain
  case invalidResponse
  case server(String)
  case certificate
  case network(URLError.Code)
  case policyChanged

  static func message(for error: Error) -> String {
    if let bridge = error as? BridgeError, let message = bridge.errorDescription { return message }
    if let urlError = error as? URLError {
      switch urlError.code {
      case .cannotConnectToHost, .cannotFindHost, .timedOut, .networkConnectionLost,
           .notConnectedToInternet, .dnsLookupFailed:
        return "Bridgeに接続できませんでした。"
      default:
        return "Bridgeとの通信に失敗しました。"
      }
    }
    return "Bridgeとの通信に失敗しました。"
  }

  var errorDescription: String? {
    switch self {
    case .invalidURL: "BridgeのURLを確認してください。"
    case .insecureURL: "BridgeはHTTPSで接続してください。"
    case .missingFingerprint: "Bridgeの証明書フィンガープリントを入力してください。"
    case .invalidCode: "8桁のペアリングコードを入力してください。"
    case .keychain: "接続トークンを保存できませんでした。"
    case .invalidResponse: "Bridgeから正しい応答がありませんでした。"
    case .server(let message): message
    case .certificate: "Bridgeの証明書が一致しません。"
    case .network: "Bridgeとの通信に失敗しました。"
    case .policyChanged: "共有設定が変更されました。"
    }
  }
}
