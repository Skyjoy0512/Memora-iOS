import Foundation

struct UnknownSampleError: Error {}

@main
struct UserFacingErrorChecks {
  static func main() {
    let offline = MemoraErrorMessage.message(for: URLError(.notConnectedToInternet))
    precondition(offline.contains("インターネット") && offline.contains("接続"))

    let timedOut = MemoraErrorMessage.message(for: URLError(.timedOut))
    precondition(timedOut.contains("時間") && timedOut.contains("もう一度"))

    let cannotConnect = MemoraErrorMessage.message(for: URLError(.cannotConnectToHost))
    precondition(cannotConnect.contains("接続できませんでした"))

    let noSpace = MemoraErrorMessage.message(for: CocoaError(.fileWriteOutOfSpace))
    precondition(noSpace.contains("空き容量"))

    let unreadable = MemoraErrorMessage.message(for: CocoaError(.fileReadNoSuchFile))
    precondition(unreadable.contains("読み込めませんでした"))

    let noPermission = MemoraErrorMessage.message(for: CocoaError(.fileReadNoPermission))
    precondition(noPermission.contains("許可がありません"))

    let unknown = MemoraErrorMessage.message(for: UnknownSampleError())
    precondition(unknown == "うまくいきませんでした。もう一度お試しください。")

    struct JapaneseFailure: LocalizedError {
      var errorDescription: String? { "自分で書いた日本語の文です。" }
    }
    precondition(MemoraErrorMessage.message(for: JapaneseFailure()) == "自分で書いた日本語の文です。")

    let redacted = MemoraErrorMessage.redactedForLog(
      "Bearer secret-token sk-1234567890abcdefg https://example.org/path?token=abc content=very-secret-record-body")
    precondition(!redacted.contains("secret-token"))
    precondition(!redacted.contains("sk-1234567890abcdefg"))
    precondition(!redacted.contains("very-secret-record-body"))
    precondition(!redacted.contains("token=abc"))

    print("UserFacingErrorChecks: passed (offline, timeout, connect, disk space, unreadable, permission, unknown, Japanese app copy, log redaction)")
  }
}
