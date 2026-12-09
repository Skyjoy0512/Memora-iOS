enum RootTabQuickAction: String, CaseIterable, Identifiable {
  case homeRecord, homeImportAudio, homeNote
  case libraryRecord, libraryFile, libraryURL
  case folderNew
  case askNewChat, askDeepResearch, askHistory

  var id: Self { self }

  var tab: RootTab {
    switch self {
    case .homeRecord, .homeImportAudio, .homeNote: .home
    case .libraryRecord, .libraryFile, .libraryURL, .folderNew: .library
    case .askNewChat, .askDeepResearch, .askHistory: .askAI
    }
  }

  var title: String {
    switch self {
    case .homeRecord: "録音を開始"
    case .homeImportAudio: "音声を取り込む"
    case .homeNote: "ノートを作成"
    case .libraryRecord: "録音を開始"
    case .libraryFile: "ファイルを追加"
    case .libraryURL: "URLを追加"
    case .folderNew: "新規フォルダ"
    case .askNewChat: "新規チャット"
    case .askDeepResearch: "Deep Research"
    case .askHistory: "チャット履歴"
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .homeRecord: .waveform
    case .homeImportAudio: .waveformBadgePlus
    case .homeNote: .squareAndPencil
    case .libraryRecord: .waveform
    case .libraryFile: .doc
    case .libraryURL: .link
    case .folderNew: .folderBadgePlus
    case .askNewChat: .squareAndPencil
    case .askDeepResearch: .magnifyingglass
    case .askHistory: .clockArrowCirclepath
    }
  }
}
