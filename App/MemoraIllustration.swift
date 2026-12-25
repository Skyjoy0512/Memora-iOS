import SwiftUI

/// The thirteen approved drawings for empty, permission and error states.
/// Each asset carries its own light and dark version.
enum MemoraIllustration: String, CaseIterable, Sendable {
  /// まだ議事録・履歴がない
  case minutes
  /// 見つからない、削除済み
  case search
  /// フォルダやライブラリが空
  case folder
  /// 全部終わった、条件に合うタスクがない
  case tasks
  /// 人・共有相手がいない
  case people
  /// 予定・定例会がない
  case calendar
  /// 資料・添付がない
  case sources
  /// Ask AI・チャットの始まり
  case chat
  /// 最近削除した項目がない
  case trash
  /// マイク・カメラなどの許可
  case mic
  /// 未接続、通信なし、準備中
  case offline
  /// 失敗、開けない
  case error
  /// テンプレート・スキル・道具がない
  case tools

  static let width: CGFloat = 232

  var image: some View {
    Image("Illustrations/\(rawValue)")
      .resizable()
      .aspectRatio(4 / 3, contentMode: .fit)
      .frame(maxWidth: Self.width)
      .accessibilityHidden(true)
  }
}
