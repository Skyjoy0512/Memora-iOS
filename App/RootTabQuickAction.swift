enum RootTabQuickAction: String, CaseIterable, Identifiable {
  case libraryRecord, libraryFile, libraryURL
  case folderNew
  case askNewChat, askDeepResearch, askHistory

  var id: Self { self }

  var tab: RootTab {
    switch self {
    case .libraryRecord, .libraryFile, .libraryURL, .folderNew: .library
    case .askNewChat, .askDeepResearch, .askHistory: .askAI
    }
  }

  var title: String {
    switch self {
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
