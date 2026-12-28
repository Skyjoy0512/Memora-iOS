import Foundation

extension MemoraModel {
  var activeNavigationPath: [LibraryRoute] {
    RootNavigation.path(tab: selectedTab, home: homePath, library: libraryPath,
                        journal: journalPath)
  }

  /// Pushes a route on the stack the person is looking at. A folder opened from
  /// Home opens in Home's own stack; one opened from the Library stays there.
  func push(_ route: LibraryRoute) {
    switch selectedTab {
    case .home:
      homePath.append(route)
    case .library:
      libraryPath.append(route)
    case .journal:
      journalPath.append(route)
    case .askAI:
      // Ask AI is a single conversation surface; a source it opens is reading
      // material, so it belongs to the Library's stack.
      libraryPath.append(route)
    }
  }

  /// Re-tapping the active tab closes an open detail without disturbing the
  /// list's scroll position. Only a tab already at its root asks the list to
  /// return to the top. Ask AI keeps its local detail in SearchView, so it
  /// always receives the request and decides there.
  func reselectTab(_ tab: RootTab) {
    guard selectedTab == tab else { return }
    switch tab {
    case .home:
      guard homePath.isEmpty else { homePath.removeAll(); return }
    case .library:
      guard libraryPath.isEmpty else { libraryPath.removeAll(); return }
    case .journal:
      guard journalPath.isEmpty else { journalPath.removeAll(); return }
    case .askAI:
      break
    }
    tabReselectRequest = RootTabReselectRequest(tab: tab)
  }

  /// The Library lists folders at its root; this opens that list.
  func openProjects() {
    isSearchActive = false
    selectedTab = .library
    libraryPath = []
  }

  /// Opens a folder in the Library, or from wherever the person already is when
  /// that is Home, so a meeting opened from Home returns to Home.
  func openProject(_ id: UUID) {
    guard space(id: id) != nil else { return }
    isSearchActive = false
    switch selectedTab {
    case .home:
      homePath = [.space(id)]
    default:
      selectedTab = .library
      libraryPath = [.space(id)]
    }
    noteProjectUsed(id)
  }

  func openSharedProject(_ id: String) {
    isSearchActive = false
    selectedTab = .library
    libraryPath = [.sharedProject(id)]
  }

  func openTask(_ id: UUID) {
    isSearchActive = false
    pendingTaskEditID = id
    selectedTab = .library
    libraryPath = [.tasks]
  }

  func openSavedMeeting(_ id: UUID) {
    isSearchActive = false
    // A saved meeting is a minute first; Home is where minutes are read, and
    // its detail links back to the folder it is filed in.
    selectedTab = .home
    homePath = [.meeting(id)]
  }
}
