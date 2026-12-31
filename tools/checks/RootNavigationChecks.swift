import Foundation

/// Navigation contracts for the current information architecture: Home, Library,
/// Journal and Ask AI. The old Projects tab is gone; its stored identifiers and folder
/// routes now live in the Library.
@main
struct RootNavigationChecks {
  static func main() {
    let project = UUID()
    let meeting = UUID()
    let otherMeeting = UUID()
    let homePath: [LibraryRoute] = [.tasks]
    let libraryPath: [LibraryRoute] = [.space(project)]
    let projectPath: [LibraryRoute] = [.space(project)]
    let citationPath: [LibraryRoute] = [.space(project), .meetingCitation(meeting, 123)]
    // Back on a list, a record that has not reported leaving yet must not keep
    // the menu bar hidden. Ask AI and recap open records outside the path.
    precondition(RootNavigation.scope(tab: .home, path: [], detailMeetingID: meeting, detailTab: .home) == .global)
    precondition(RootNavigation.scope(tab: .library, path: [.allFiles], detailMeetingID: meeting, detailTab: .library) == .global)
    precondition(RootNavigation.scope(tab: .askAI, path: [], detailMeetingID: meeting, detailTab: .askAI) == .file(meeting))
    precondition(RootNavigation.scope(tab: .journal, path: [.journalRecap(.now)], detailMeetingID: meeting, detailTab: .journal) == .file(meeting))
    precondition(RootNavigation.scope(tab: .library, path: citationPath, detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.projectID(in: citationPath) == nil)
    precondition(RootTab.allCases == [.home, .library, .journal, .askAI])
    precondition(RootTab.allCases.map(\.title) == ["ホーム", "ライブラリ", "ジャーナル", "Ask AI"])
    precondition(RootTab.restored(from: "files") == .library)
    precondition(RootTab.restored(from: "library") == .library)
    precondition(RootTab.restored(from: "projects") == .library)
    precondition(RootTab.restored(from: "tasks") == .home)
    precondition(RootTab.restored(from: "home") == .home)
    precondition(RootTab.restored(from: "journal") == .journal)
    precondition(RootTab.restored(from: "unknown") == .home)
    precondition(RootTab.restored(from: "") == .home)
    precondition(RootNavigation.showsPrimaryTabs(in: []))
    precondition(RootNavigation.showsPrimaryTabs(in: homePath))
    precondition(RootNavigation.showsPrimaryTabs(in: projectPath))
    precondition(!RootNavigation.showsPrimaryTabs(in: citationPath))
    precondition(!RootNavigation.showsPrimaryTabs(in: [.projectChat(UUID())]))

    for tab in RootTab.allCases {
      let path = RootNavigation.path(tab: tab, home: homePath, library: libraryPath, journal: [.meeting(meeting)])
      let expected: [RootTab: [LibraryRoute]] = [.home: homePath, .library: libraryPath,
        .journal: [.meeting(meeting)], .askAI: []]
      precondition(path == expected[tab])
      let expectedProject: [RootTab: UUID?] = [.home: nil, .library: project, .journal: nil, .askAI: nil]
      precondition(RootNavigation.projectID(in: path) == expectedProject[tab])
    }
    // Home and Library never share a stack, even when both have one.
    precondition(RootNavigation.path(tab: .home, home: homePath, library: libraryPath) == homePath)
    precondition(RootNavigation.path(tab: .library, home: homePath, library: libraryPath) == libraryPath)

    precondition(RootNavigation.scope(tab: .library, path: projectPath, detailMeetingID: otherMeeting, detailTab: .home) == .space(project))
    precondition(RootNavigation.scope(tab: .home, path: projectPath, detailMeetingID: otherMeeting, detailTab: .library) == .space(project))
    precondition(RootNavigation.scope(tab: .home, path: projectPath + [.meeting(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.scope(tab: .library, path: projectPath + [.transcript(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.projectID(in: projectPath + [.meeting(meeting)]) == nil)
    precondition(RootNavigation.projectID(in: [.sharedProject("team")]) == nil)
    // A root has no folder; nothing survives a pop.
    precondition(RootNavigation.projectID(in: []) == nil)
    precondition(RootNavigation.projectID(in: [.projectSources(project)]) == project)
    precondition(RootNavigation.projectID(in: [.projectSources(nil)]) == nil)
    precondition(RootNavigation.scope(tab: .library, path: [.projectSources(project)], detailMeetingID: nil) == .space(project))
    precondition(RootNavigation.scope(tab: .library, path: [.projectSources(nil)], detailMeetingID: nil) == .global)
    for tab in [RootTab.home, .library] {
      let related: [LibraryRoute] = [.space(project), .projectTasks(project)]
      precondition(RootNavigation.projectID(in: related) == project)
      precondition(RootNavigation.scope(tab: tab, path: related, detailMeetingID: nil) == .space(project))
      precondition(RootNavigation.scope(tab: .askAI, path: related, detailMeetingID: nil) == .global)
      precondition(RootNavigation.scope(tab: tab, path: related + [.meeting(meeting)], detailMeetingID: nil) == .file(meeting))
      precondition(RootNavigation.projectID(in: [.tasks]) == nil)
      for path: [LibraryRoute] in [[], [.projectSources(project)], [.projectChats(project)], [.people], [.documents]] {
        precondition(RootNavigation.searchCoversScreen(tab: tab, path: path, isSearching: true, isSelectingFiles: false))
        precondition(!RootNavigation.searchCoversScreen(tab: tab, path: path, isSearching: false, isSelectingFiles: false))
      }
      for path: [LibraryRoute] in [[.projectSources(project), .projectSource(UUID())], [.meeting(meeting)], [.projectTasks(project)],
        [.people, .person(UUID())], [.documents, .document(UUID())]] {
        precondition(!RootNavigation.searchCoversScreen(tab: tab, path: path, isSearching: true, isSelectingFiles: true))
      }
    }
    precondition(RootNavigation.searchCoversScreen(tab: .library, path: [], isSearching: false, isSelectingFiles: true))
    precondition(RootNavigation.searchCoversScreen(tab: .home, path: [], isSearching: false, isSelectingFiles: true))
    precondition(RootNavigation.searchCoversScreen(tab: .library, path: [.allMeetings], isSearching: false, isSelectingFiles: true))
    precondition(!RootNavigation.searchCoversScreen(tab: .askAI, path: [], isSearching: true, isSelectingFiles: true))
    let documentPath = projectPath + [.document(UUID())]
    precondition(RootNavigation.projectID(in: documentPath) == nil)
    precondition(!RootNavigation.showsPrimaryTabs(in: documentPath))
    precondition(RootNavigation.scope(tab: .library, path: documentPath, detailMeetingID: nil) == .space(project))
    precondition(RootNavigation.scope(tab: .library, path: [.documents, .document(UUID())], detailMeetingID: nil) == .global)
    precondition(RootNavigation.scope(tab: .home, path: [], detailMeetingID: nil) == .global)
    precondition(RootNavigation.scope(tab: .library, path: [.meeting(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.scope(tab: .askAI, path: projectPath, detailMeetingID: meeting) == .global)
    precondition(RootNavigation.scope(tab: .home, path: [], detailMeetingID: otherMeeting) == .global)
    precondition(RootNavigation.scope(tab: .home, path: projectPath, detailMeetingID: meeting, detailTab: .home) == .space(project))
    precondition(RootNavigation.scope(tab: .askAI, path: [], detailMeetingID: meeting, detailTab: .askAI) == .file(meeting))
    for tab in [RootTab.home, .library] {
      precondition(RootNavigation.offersCapture(tab: tab, path: []))
      precondition(RootNavigation.offersCapture(tab: tab, path: [.space(project)]))
      precondition(!RootNavigation.offersCapture(tab: tab, path: [.space(project)], folderTab: .chat))
      precondition(RootNavigation.offersCapture(tab: tab, path: [.space(project)], folderTab: .files))
      precondition(!RootNavigation.offersCapture(tab: tab, path: [.projectChats(project)]))
      precondition(!RootNavigation.offersCapture(tab: tab, path: [.projectChat(UUID())]))
      for path: [LibraryRoute] in [[.tasks], [.documents], [.people], [.person(UUID())],
        [.document(UUID())], [.meeting(meeting)], [.transcript(meeting)],
        [.sharedProject("team")], [.space(project), .projectTasks(project)]] {
        precondition(!RootNavigation.offersCapture(tab: tab, path: path))
      }
    }
    precondition(!RootNavigation.offersCapture(tab: .askAI, path: []))
    print("RootNavigationChecks: passed (Home/Library/Journal/Ask AI tabs, legacy IDs, isolated stacks, recording destination, AI scopes)")
  }
}
