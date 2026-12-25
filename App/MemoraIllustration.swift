import SwiftUI

/// The approved drawings: thirteen for empty, permission and error states, and
/// thirteen for connections and setup.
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

  // 設定とつながりの絵
  /// カレンダーなど、外の予定や道具をつなぐ
  case link
  /// 録音デバイスを探す
  case device
  /// Mac（Memora Bridge）とつなぐ
  case mac
  /// アプリのロック
  case lock
  /// 声の登録
  case voice
  /// 端末内モデルの取得
  case download
  /// 接続・確認ができた（動かさない場所用）
  case done
  /// AIクレジット
  case ink
  /// バックアップ
  case jar
  /// 共有・招待が届く
  case letter
  /// AIの記憶
  case notebook
  /// 場所の記録
  case place
  /// 新機能のお知らせ（まだ使う画面はない）
  case gift

  static let width: CGFloat = 232

  var image: some View {
    Image("Illustrations/\(rawValue)")
      .resizable()
      .aspectRatio(4 / 3, contentMode: .fit)
      .frame(maxWidth: Self.width)
      .accessibilityHidden(true)
  }
}
