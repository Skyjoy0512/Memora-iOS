/// Top-level settings rows. Each row opens one focused screen; the stored raw
/// values remain the accessibility identifiers used by tests and deep links.
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
  case transcription
  case voice
  case recorderDevice
  case aiModel
  case summaryStyle
  case askAIMemory
  case integrations
  case workspace
  case appearance
  case privacy
  case data
  case recentlyDeleted
  case about
  #if DEBUG
  case diagnostics
  #endif

  var id: String { rawValue }
  static var groups: [String] { ["録音", "AI", "つながり", "このiPhone", "サポート"] }

  var group: String {
    switch self {
    case .transcription, .voice, .recorderDevice: "録音"
    case .aiModel, .summaryStyle, .askAIMemory: "AI"
    case .integrations, .workspace: "つながり"
    case .appearance, .privacy, .data, .recentlyDeleted: "このiPhone"
    case .about: "サポート"
    #if DEBUG
    case .diagnostics: "サポート"
    #endif
    }
  }

  var title: String {
    switch self {
    case .transcription: "文字起こし"
    case .voice: "話者と声"
    case .recorderDevice: "録音デバイス"
    case .aiModel: "使うAI"
    case .summaryStyle: "要約のしかた"
    case .askAIMemory: "Ask AIの記憶とスキル"
    case .integrations: "連携サービス"
    case .workspace: "ワークスペースと共有"
    case .appearance: "表示と触覚"
    case .privacy: "ロックと外部送信"
    case .data: "容量とバックアップ"
    case .recentlyDeleted: "最近削除した項目"
    case .about: "ヘルプ・規約・ライセンス"
    #if DEBUG
    case .diagnostics: "診断とプレビュー"
    #endif
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .transcription: .waveform
    case .voice: .personWave2
    case .recorderDevice: .dotRadiowavesLeftAndRightFill
    case .aiModel: .sparkles
    case .summaryStyle: .docText
    case .askAIMemory: .noteText
    case .integrations: .plugsConnected
    case .workspace: .person2
    case .appearance: .sliderHorizontal3
    case .privacy: .lockShield
    case .data: .internaldrive
    case .recentlyDeleted: .trash
    case .about: .questionmarkCircle
    #if DEBUG
    case .diagnostics: .rectangleStack
    #endif
    }
  }
}
