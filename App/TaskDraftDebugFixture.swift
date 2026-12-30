#if DEBUG
import Foundation

/// Deterministic replies for UI checks. Release builds never compile this.
/// Pass `-MEMORA_TASK_DRAFT_FIXTURE outline|slow|failure` as a launch argument.
enum TaskDraftDebugFixture {
  enum Mode: String {
    case outline
    case slow
    case failure
  }

  static var mode: Mode? {
    let raw = ProcessInfo.processInfo.environment["MEMORA_TASK_DRAFT_FIXTURE"]
      ?? UserDefaults.standard.string(forKey: "MEMORA_TASK_DRAFT_FIXTURE")
    return raw.flatMap(Mode.init(rawValue:))
  }

  static var isEnabled: Bool { mode != nil }

  static func text(for kind: MemoraDocumentKind) -> String {
    switch kind {
    case .document:
      """
      # 試用のお願い

      田中さま

      1月第2週から、使い心地を教えてください。
      気づいたことがあれば、3点までお聞かせください。
      """
    case .slides:
      """
      # まず5人に試してもらう
      - 部長に、始める許可をもらう
      > はじめに結論を話す
      # 試した人の声
      - 持ち手：太いと疲れる
      - 時間：30分を超えると疲れる
      # 1月から順に進める
      - 1月第2週：5人に渡す
      - 1月末：声をまとめる
      - 2月：公開の日を決める
      # 決めてほしいこと
      - 持ち手を細くしてよいか：1/8までに
      """
    }
  }

  static func pauseIfNeeded() async {
    guard mode == .slow else { return }
    try? await Task.sleep(for: .seconds(6))
  }

  /// Stable time for visual baselines of the debug draft flow.
  static let referenceDate = Date(timeIntervalSince1970: 1_798_614_600)
}
#endif
