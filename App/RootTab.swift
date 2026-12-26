enum RootTab: String, Hashable, CaseIterable, Identifiable {
  // Home is what needs attention today: the next meetings and the minutes they
  // leave behind. Library holds everything that has accumulated. Journal reads
  // one day at a time, work and life together. Ask AI reads across all of them. Library keeps the older "files" raw value so a saved
  // selection from before the folder redesign still resolves.
  case home
  case library = "files"
  case journal
  case askAI

  var id: Self { self }

  // Projects became the Library; an unknown value opens Home rather than
  // nothing.
  static func restored(from value: String) -> Self {
    switch value {
    case "projects", "library": .library
    case "tasks": .home
    default: Self(rawValue: value) ?? .home
    }
  }

  var title: String {
    switch self {
    case .home: "ホーム"
    case .library: "ライブラリ"
    case .journal: "ジャーナル"
    case .askAI: "Ask AI"
    }
  }

  var symbol: MemoraIcon {
    switch self {
    case .home: .house
    case .library: .folder
    case .journal: .journal
    case .askAI: .chatBubble
    }
  }

  var filledSymbol: MemoraIcon {
    switch self {
    case .home: .houseFill
    case .library: .folderFill
    case .journal: .journalFill
    case .askAI: .chatBubbleFill
    }
  }

  /// The hand-drawn tab glyphs: the outline row uses these keys outside the
  /// selection lens, and the filled row uses the `-fill` drawings inside it.
  var handGlyphKey: String {
    switch self {
    case .home: "house"
    case .library: "folder"
    case .journal: "notebook"
    case .askAI: "message-circle"
    }
  }

  var filledHandGlyphKey: String { "\(handGlyphKey)-fill" }
}
