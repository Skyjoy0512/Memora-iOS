#if DEBUG
import Foundation

/// Deterministic slowly growing reply for UI checks of conversation scroll.
/// Pass `-MEMORA_AI_STREAM_FIXTURE slow` as a launch argument.
enum AIStreamDebugFixture {
  static var isSlow: Bool {
    let raw = ProcessInfo.processInfo.environment["MEMORA_AI_STREAM_FIXTURE"]
      ?? UserDefaults.standard.string(forKey: "MEMORA_AI_STREAM_FIXTURE")
    return raw == "slow"
  }

  static let chunks: [String] = {
    let first = [
    "来週の打ち合わせに向けて、記録から確認できた点を整理しました。\n\n",
    "公開範囲は社内に限定し、来週水曜までに田中さんが最終確認します。\n\n",
    "まず、参加者に共有する内容は三つに分けます。\n\n",
    "一つ目は、今回決まった公開の手順と担当です。\n\n",
    "二つ目は、まだ決まっていない確認事項と期限です。\n\n",
    "三つ目は、次回までに集める意見とその聞き方です。\n\n",
    "担当ごとの作業は、記録に残っている範囲だけでまとめます。\n\n",
    "田中さんは水曜日の午前中に最終確認を行います。\n\n",
    "佐藤さんは確認結果を共有し、必要な修正を反映します。\n\n",
    "鈴木さんは参加者からの質問を一覧にして残します。\n\n",
    "期限の近いものから順に並べ、変更があれば記録を直します。\n\n",
    "決まっていないことは、決まったことと混ぜずに分けて書きます。\n\n",
    "数字や日付は、記録で確認できたものだけを使います。\n\n",
    "確認が必要なところには、その旨を短く添えます。\n\n",
    "共有する前に、読む人が次に何をするか分かるかを見直します。\n\n",
    "最後に、今回の内容を記録へ戻して終わります。ここまで読みました。",
    ]
    return Array(first + first.prefix(14).map { "あらためて、\($0)" } + ["確認できた点は以上です。"])
  }()
}
#endif
