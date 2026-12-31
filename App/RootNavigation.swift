import Foundation

enum RootNavigation {
  /// Collections and folder workspaces can switch tabs in place. Reading and
  /// editing routes give the bottom edge to their contextual controls.
  static func showsPrimaryTabs(in path: [LibraryRoute]) -> Bool {
    switch path.last {
    case nil, .space, .sharedProject, .tasks, .documents, .people, .allMeetings,
      .projectTasks, .projectSources, .projectChats, .unfiled, .allFiles, .favoriteFolders,
      .folderRules:
      return true
    default:
      return false
    }
  }

  static func offersCapture(tab: RootTab, path: [LibraryRoute],
                            folderTab: ProjectWorkspaceTab = .overview) -> Bool {
    guard tab != .askAI else { return false }
    switch path.last {
    case nil, .projectSources, .unfiled, .allFiles, .favoriteFolders:
      return true
    case .space:
      return folderTab != .chat
    default:
      return false
    }
  }

  static func searchCoversScreen(tab: RootTab, path: [LibraryRoute], isSearching: Bool, isSelectingFiles: Bool) -> Bool {
    guard tab != .askAI else { return false }
    if isSearching, tab == .home, path.isEmpty { return true }
    if isSearching {
      switch path.last {
      case nil, .projectSources, .projectChats, .people, .documents, .allFiles, .unfiled:
        return true
      default:
        break
      }
    }
    // Selection can happen at the Library root or inside a folder workspace;
    // both give the bottom edge to the selection bar.
    if isSelectingFiles, tab == .library {
      switch path.last {
      case nil, .space, .allFiles, .unfiled, .favoriteFolders, .allMeetings: return true
      default: break
      }
    }
    if isSelectingFiles, tab == .home, path.isEmpty { return true }
    return false
  }

  static func path(tab: RootTab, home: [LibraryRoute], library: [LibraryRoute],
                   journal: [LibraryRoute] = []) -> [LibraryRoute] {
    switch tab {
    case .home: home
    case .library: library
    case .journal: journal
    case .askAI: []
    }
  }

  static func projectID(in path: [LibraryRoute]) -> UUID? {
    switch path.last {
    case .space(let id): id
    case .projectTasks(let id): id
    case .projectSources(let id), .projectChats(let id): id
    case .folderRules(let id): id
    default: nil
    }
  }

  static func scope(tab: RootTab, path: [LibraryRoute], detailMeetingID: UUID?, detailTab: RootTab? = nil) -> AIQueryScope {
    // A detail can be pushed inside Ask AI without entering a value-based path.
    // Its origin also prevents an outgoing tab's detail leaking into the next tab.
    // A screen with the menu bar is never a record: its own path says so at
    // once, while the record that was just left is still animating away.
    let showsRecord = tab == .askAI || !showsPrimaryTabs(in: path)
    if let detailMeetingID, detailTab == tab, showsRecord { return .file(detailMeetingID) }
    guard tab != .askAI else { return .global }
    switch path.last {
    case .meeting(let id), .transcript(let id), .meetingCitation(let id, _): return .file(id)
    case .space(let id): return .space(id)
    case .projectTasks(let id): return .space(id)
    case .projectSources(let id), .projectChats(let id): return id.map(AIQueryScope.space) ?? .global
    case .document: return projectID(in: Array(path.dropLast())).map(AIQueryScope.space) ?? .global
    default: return .global
    }
  }
}
