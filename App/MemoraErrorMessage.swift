import Foundation
import os

/// One place turns an error into a short Japanese sentence for the screen.
/// The original description is kept only in the private log, with credential-
/// shaped tokens and long request bodies redacted.
enum MemoraErrorMessage {
  static let fallback = "うまくいきませんでした。もう一度お試しください。"
  private static let logger = Logger(subsystem: "app.memora", category: "UserFacingError")

  static func message(for error: Error) -> String {
    log(error)
    if let urlError = error as? URLError {
      return message(for: urlError)
    }
    if let cocoaError = error as? CocoaError {
      return message(for: cocoaError)
    }
    let localized = (error as NSError).localizedDescription
    if containsJapanese(localized) {
      return localized
    }
    return fallback
  }

  private static func message(for error: URLError) -> String {
    switch error.code {
    case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff:
      return "インターネットに接続されていません。接続を確認して、もう一度お試しください。"
    case .timedOut:
      return "通信に時間がかかりすぎました。電波の良い所でもう一度お試しください。"
    case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed,
         .networkConnectionLost, .secureConnectionFailed, .serverCertificateUntrusted,
         .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot,
         .serverCertificateNotYetValid, .badServerResponse, .zeroByteResource:
      return "サーバーに接続できませんでした。時間をおいてもう一度お試しください。"
    case .userAuthenticationRequired, .userCancelledAuthentication, .noPermissionsToReadFile:
      return "アクセスする許可がありません。設定を確認して、もう一度お試しください。"
    case .fileDoesNotExist, .fileIsDirectory, .resourceUnavailable:
      return "ファイルを開けませんでした。ファイルが残っているか確認してください。"
    case .cancelled:
      return "処理を中止しました。"
    default:
      return fallback
    }
  }

  private static func message(for error: CocoaError) -> String {
    switch error.code {
    case .fileWriteOutOfSpace:
      return "空き容量が足りません。不要なデータを減らしてから、もう一度お試しください。"
    case .fileReadNoPermission, .fileWriteNoPermission:
      return "ファイルを開く許可がありません。設定を確認して、もう一度お試しください。"
    case .fileReadNoSuchFile, .fileNoSuchFile, .fileReadCorruptFile, .fileReadUnknown,
         .fileReadInvalidFileName, .fileReadInapplicableStringEncoding,
         .fileReadUnsupportedScheme, .fileReadTooLarge, .fileReadUnknownStringEncoding,
         .fileWriteInvalidFileName, .fileWriteFileExists:
      return "ファイルを読み込めませんでした。ファイルが残っているか、開ける状態か確認してください。"
    case .fileWriteVolumeReadOnly:
      return "保存先に書き込めませんでした。空き容量と保存先を確認して、もう一度お試しください。"
    default:
      return fallback
    }
  }

  private static func containsJapanese(_ text: String) -> Bool {
    text.unicodeScalars.contains { scalar in
      (0x3040...0x30FF).contains(scalar.value) ||
        (0x3400...0x9FFF).contains(scalar.value) ||
        (0xFF66...0xFF9D).contains(scalar.value)
    }
  }

  private static func log(_ error: Error) {
    let original = (error as NSError).localizedDescription
    let redacted = redactedForLog(original)
    logger.error("User-facing error (\(error as NSError).domain, code \((error as NSError).code)): \(redacted, privacy: .private)")
  }

  /// Keeps the original sentence in the private log but strips key-shaped
  /// tokens, bearer headers and long content so credentials and record text do
  /// not enter diagnostics.
  static func redactedForLog(_ text: String) -> String {
    var value = text
    let patterns = [
      #"(?i)(sk-|AIza|ghp_|gho_|AKIA|Bearer\s+)[A-Za-z0-9_\-\.]+"#,
      #"(?i)(api[_-]?key|token|secret|password|authorization)\s*[:=]\s*\S+"#,
      #"(?i)(content|body|text|question|prompt|transcript|summary|message|memo|record|note|file|filename|query|answer|email|mail|address)\s*[:=]\s*\S+"#,
      #"https?://[^\s]+\?[^\s]+"#,
    ]
    for pattern in patterns {
      if let regex = try? NSRegularExpression(pattern: pattern) {
        value = regex.stringByReplacingMatches(in: value, range: NSRange(value.startIndex..., in: value),
          withTemplate: "[redacted]")
      }
    }
    if value.count > 240 {
      value = String(value.prefix(240)) + "…"
    }
    return value
  }
}

extension Error {
  /// Screen copy for any error; never the raw system description.
  var memoraUserMessage: String {
    MemoraErrorMessage.message(for: self)
  }
}
