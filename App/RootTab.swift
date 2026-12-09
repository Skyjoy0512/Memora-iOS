enum RootTab: String, Hashable, CaseIterable, Identifiable {
  // Home is what needs attention today: the next meetings and the minutes they
  // leave behind. Library holds everything that has accumulated. Ask AI reads
  // across both. Library keeps the older "files" raw value so a saved
  // selection from before the folder redesign still resolves.
  case home
  case library = "files"
  case askAI

  var id: Self { self }

  // The middle tab used to be Projects, and before that Home meant the journal.
  // Both lead to the Library now; an unknown value opens Home rather than
  // nothing.
  static func restored(from value: String) -> Self {
    switch value {
    case "projects", "library": .library
    case "journal", "tasks": .home
    default: Self(rawValue: value) ?? .home
    }
  }

  var title: String {
    switch self {
    case .home: "ホーム"
    case .library: "ライブラリ"
    case .askAI: "Ask AI"
    }
  }

  var symbol: MemoraIcon {
    switch self {
    case .home: .house
    case .library: .folder
    case .askAI: .chatBubble
    }
  }

  var filledSymbol: MemoraIcon {
    switch self {
    case .home: .houseFill
    case .library: .folderFill
    case .askAI: .chatBubbleFill
    }
  }
}
