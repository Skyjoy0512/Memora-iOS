import Foundation

/// Why an answer could not be produced. Told apart so the app can say which
/// one it was instead of always blaming the engine.
enum AIAnswerFailure: String, Error, Equatable, Sendable, Codable {
  /// No engine can run on this device at all.
  case noEngine
  /// The on-device model exists but is not ready yet.
  case engineNotReady
  /// The request was larger than the on-device model's context, even after a
  /// smaller retry.
  case contextTooLarge
  /// The on-device model does not support the language of the request.
  case unsupportedLanguage
  /// The on-device model declined for a safety reason.
  case guardrail
  /// The on-device model's assets are not available on this device.
  case assetsUnavailable
  /// An engine that needs a bundled model, which this build does not ship.
  case notBundled
  case missingKey
  /// The provider rejected the key.
  case unauthorized
  /// The chosen model id does not exist for this key, usually because the
  /// provider renamed or retired it.
  case modelUnavailable
  /// The model declined to answer for a safety reason.
  case refused
  case rateLimited
  /// The provider answered with an error.
  case server
  case network
  /// The provider did not answer in time. Long summaries take minutes, so this
  /// is told apart from having no connection at all.
  case timedOut
  case providerTimedOut
  case providerUnavailable
  case providerInterrupted
  case generationFailed
  case onDeviceTimedOut
  /// The connection dropped mid-answer, usually because the app left the
  /// screen while a long answer was still being written.
  case connectionLost
  case contextChanged
  case recordAccessDenied
  /// The request was superseded, so there is nothing to show.
  case cancelled
  case empty
  /// The chosen provider cannot answer questions.
  case unsupportedProvider
  /// The question was only an attachment no engine can read.
  case attachmentNotAnalysed
  case recordContentUnavailable
  /// Memora Intelligence refused: the month's credits are used up.
  case outOfCredits
  /// Memora Intelligence is chosen but its server is not connected yet.
  case serviceNotConnected
  /// The ChatGPT sign-in is missing, expired or no longer allowed.
  case chatGPTSignInNeeded
  /// ChatGPT says the plan or this app has used up what it allows for now.
  case chatGPTLimitReached
  /// The person did not agree to send this request to the cloud company.
  case consentDenied
  case executionLimit

  /// What to tell the person. Cancellation says nothing because a newer
  /// request has already replaced this one.
  var message: String {
    switch self {
    case .noEngine:
      "このiPhoneでは端末内AIを使えません。設定の「使うAI」でクラウドAIを選ぶと回答できます。"
    case .engineNotReady:
      "端末内モデルの準備ができていません。少し待って、もう一度お試しください。"
    case .contextTooLarge:
      "この内容は選んだAIの上限を超えています。範囲を絞るか、別のAIを選んでください。"
    case .unsupportedLanguage:
      "この言語は端末内AIが対応していません。設定の「使うAI」でクラウドAIを選ぶと回答できます。"
    case .guardrail:
      "安全上の理由で端末内AIが回答を控えました。質問や記録の内容を変えてお試しください。"
    case .assetsUnavailable:
      "端末内モデルの準備ができていません。少し待って、もう一度お試しください。"
    case .notBundled:
      "端末内のモデルがまだ入っていません。設定の「使うAI」で別のAIを選んでください。"
    case .missingKey:
      "APIキーが設定されていません。設定の「使うAI」でキーを保存してください。"
    case .outOfCredits:
      "今月のAIクレジットを使い切りました（APIの残高不足の場合もあります）。プランを変えるか、来月まで端末内AIをお使いください。"
    case .serviceNotConnected:
      "Memora Intelligenceはまだ接続されていません。設定の「使うAI」で端末内AIか自分のAPIキーを選んでください。"
    case .chatGPTSignInNeeded:
      "ChatGPTとの接続を確かめられませんでした。通信を確かめ、続くときは設定の「使うAI」でログインし直してください。"
    case .chatGPTLimitReached:
      "ChatGPTで使える分の上限に届きました。残りはChatGPTの設定の「使用状況」で見られます。それまでは別のAIを選んでください。"
    case .unauthorized:
      "APIキーが受け付けられませんでした。設定の「使うAI」でキーを確認してください。"
    case .modelUnavailable:
      "選んだモデルはこのAPIキーでは使えません。設定の「使うAI」でモデルを選び直してください。"
    case .refused:
      "安全上の理由でAIが回答を控えました。質問や記録の内容を変えてお試しください。"
    case .rateLimited:
      "APIの利用上限に達したか、残高が足りません。少し待つか、AIサービスの管理画面で残高を確認してください。"
    case .server:
      "AIのサーバーが応答できない状態です。少し待って、もう一度お試しください。"
    case .timedOut:
      "AIからの応答が時間内に届きませんでした。送信が済んでいる場合は、料金がかかっていることがあります。"
    case .providerTimedOut:
      "AIサービスの応答が時間内に届きませんでした。料金がかかっている場合があります。利用履歴を確認してから、もう一度お試しください。"
    case .providerUnavailable:
      "AIサービスを一時的に利用できません。自動では送り直していません。"
    case .providerInterrupted:
      "AIサービスが途中で止まり、要約は届いていません。料金がかかっている場合があります。利用履歴を確認してから、もう一度お試しください。"
    case .generationFailed:
      "端末内AIが途中で止まりました。文字起こしと前の要約は残っています。もう一度お試しください。"
    case .onDeviceTimedOut:
      "端末内AIが時間内に終わりませんでした。文字起こしは残っています。範囲を短くするか、別のAIを選んでください。"
    case .connectionLost:
      "AIとの通信が途中で切れました。要約が終わるまで、アプリを開いたままにしてお試しください。"
    case .contextChanged:
      "元の情報か許可が変わったため、回答を止めました。内容を確認して、もう一度質問してください。"
    case .recordAccessDenied:
      "この記録は外部AIへの送信が許可されていません。記録のプライバシー設定で許可するか、端末内AIを選んでください。内容は送信していません。"
    case .network:
      "インターネットにつながっていません。接続を確認してください。"
    case .cancelled:
      ""
    case .empty:
      "回答が届きませんでした。もう一度お試しください。"
    case .unsupportedProvider:
      "このAIサービスは回答作成に対応していません。設定の「使うAI」で別のAIサービスを選んでください。"
    case .attachmentNotAnalysed:
      "添付の文字を読み取れませんでした。テキスト・PDF・文字の写った画像に替えるか、添付を外して送ってください。"
    case .recordContentUnavailable:
      "この記録にはAIが参照できる本文がありません。文字起こし・要約・メモを追加するか、読める資料を添付してください。記録と保存済みファイルはそのままです。"
    case .consentDenied:
      "送信をやめました。内容は送信していません。クラウドAIを使うには、もう一度操作して送信先への同意を確認してください。"
    case .executionLimit:
      "この依頼の実行時間またはデータ量の上限に達したため停止しました。作業は未完了です。実行済みの操作を確認し、必要な続きだけを依頼してください。"
    }
  }
}
