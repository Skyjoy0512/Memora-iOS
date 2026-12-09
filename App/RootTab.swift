enum RootTab: String, Hashable, CaseIterable, Identifiable {
  // Library gathers what was captured today; Projects is where knowledge is
  // accumulated on purpose; Ask AI is the intelligence over both. Raw values
  // for Library and Ask AI are unchanged, so a saved selection still resolves.
  case library = "files"
  case projects = "projects"
  case askAI

  var id: Self { self }

  // Older builds saved the journal and task destinations under Home. Both now
  // belong to Projects, which owns the middle tab; an unknown value falls back
  // to Library rather than opening nothing.
  static func restored(from value: String) -> Self {
    switch value {
    case "home", "journal", "tasks": .projects
    case "library": .library
    default: Self(rawValue: value) ?? .library
    }
  }

  var title: String {
    switch self {
    case .projects: "プロジェクト"
    case .library: "ライブラリ"
    case .askAI: "Ask AI"
    }
  }

  var symbol: MemoraIcon {
    switch self {
    case .projects: .rectangleStack
    case .library: .folder
    case .askAI: .chatBubble
    }
  }

  var filledSymbol: MemoraIcon {
    switch self {
    case .projects: .rectangleStackFill
    case .library: .folderFill
    case .askAI: .chatBubbleFill
    }
  }
}
