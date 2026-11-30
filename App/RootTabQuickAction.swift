enum RootTabQuickAction: String, CaseIterable, Identifiable {
  case libraryRecord, libraryFile, libraryURL, libraryProject
  case journalEvent, journalWrite, journalToday
  case askNewChat, askDeepResearch, askHistory

  var id: Self { self }

  var tab: RootTab {
    switch self {
    case .libraryRecord, .libraryFile, .libraryURL, .libraryProject: .library
    case .journalEvent, .journalWrite, .journalToday: .home
    case .askNewChat, .askDeepResearch, .askHistory: .askAI
    }
  }

  var title: String {
    switch self {
    case .libraryRecord: "録音を開始"
    case .libraryFile: "ファイルを追加"
    case .libraryURL: "URLを追加"
    case .libraryProject: "新規プロジェクト"
    case .journalEvent: "イベントを追加"
    case .journalWrite: "日記を書く"
    case .journalToday: "今日に移動"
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
    case .libraryProject: .folderBadgePlus
    case .journalEvent: .calendarBadgePlus
    case .journalWrite, .askNewChat: .squareAndPencil
    case .journalToday: .calendar
    case .askDeepResearch: .magnifyingglass
    case .askHistory: .clockArrowCirclepath
    }
  }
}
