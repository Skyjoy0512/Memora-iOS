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
  case notifications
  case appearance
  case privacy
  case data
  case recentlyDeleted
  case about
  #if DEBUG
  case diagnostics
  #endif

  var id: String { rawValue }
  static var groups: [String] { ["録音と要約", "AIとつながり", "このiPhone", "サポート"] }

  /// The four topics whose state is worth seeing at a glance. They are the
  /// large tiles at the top; every other topic is a row.
  static var overview: [SettingsCategory] { [.transcription, .aiModel, .notifications, .data] }

  /// The heading this topic's row stands under, or nil for an overview tile.
  var group: String? {
    switch self {
    case .transcription, .aiModel, .notifications, .data: nil
    case .voice, .recorderDevice, .summaryStyle: "録音と要約"
    case .askAIMemory, .integrations, .workspace: "AIとつながり"
    case .privacy, .appearance, .recentlyDeleted: "このiPhone"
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
    case .notifications: "お知らせ"
    case .appearance: "明るさと震え"
    case .privacy: "ロックと外部送信"
    case .data: "容量とバックアップ"
    case .recentlyDeleted: "最近削除した項目"
    case .about: "ヘルプと規約"
    #if DEBUG
    case .diagnostics: "診断とプレビュー"
    #endif
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .transcription: .waveform
    case .voice: .person2
    case .recorderDevice: .antennaRadiowavesLeftAndRight
    case .aiModel: .cpu
    case .summaryStyle: .docRichtext
    case .askAIMemory: .noteText
    case .integrations: .plugsConnected
    case .workspace: .person3
    case .notifications: .bell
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
