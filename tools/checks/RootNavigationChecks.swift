import Foundation

@main
struct RootNavigationChecks {
  static func main() {
    let project = UUID()
    let meeting = UUID()
    let otherMeeting = UUID()
    let libraryPath: [LibraryRoute] = [.tasks]
    let projectPath: [LibraryRoute] = [.space(project)]
    let citationPath: [LibraryRoute] = [.space(project), .meetingCitation(meeting, 123)]
    precondition(RootNavigation.scope(tab: .projects, path: citationPath, detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.projectID(in: citationPath) == nil)
    precondition(RootTab.allCases == [.library, .projects, .askAI])
    precondition(RootTab.allCases.map(\.title) == ["ライブラリ", "プロジェクト", "Ask AI"])
    precondition(RootTab.restored(from: "files") == .library)
    precondition(RootTab.restored(from: "library") == .library)
    precondition(RootTab.restored(from: "projects") == .projects)
    precondition(RootTab.restored(from: "tasks") == .projects)
    precondition(RootTab.restored(from: "home") == .projects)
    precondition(RootTab.restored(from: "journal") == .projects)
    precondition(RootTab.restored(from: "unknown") == .library)
    precondition(RootTab.restored(from: "") == .library)
    precondition(RootNavigation.showsPrimaryTabs(in: []))
    precondition(RootNavigation.showsPrimaryTabs(in: libraryPath))
    precondition(RootNavigation.showsPrimaryTabs(in: projectPath))
    precondition(!RootNavigation.showsPrimaryTabs(in: citationPath))
    precondition(!RootNavigation.showsPrimaryTabs(in: [.projectChat(UUID())]))

    for tab in RootTab.allCases {
      let path = RootNavigation.path(tab: tab, projects: projectPath, library: libraryPath)
      let expected: [RootTab: [LibraryRoute]] = [.projects: projectPath, .library: libraryPath, .askAI: []]
      precondition(path == expected[tab])
      precondition(RootNavigation.projectID(in: path) == (tab == .projects ? project : nil))
    }
    // Library and Projects never share a stack, even when both have one.
    precondition(RootNavigation.path(tab: .library, projects: projectPath, library: libraryPath) == libraryPath)
    precondition(RootNavigation.path(tab: .projects, projects: projectPath, library: libraryPath) == projectPath)

    precondition(RootNavigation.scope(tab: .projects, path: projectPath, detailMeetingID: otherMeeting, detailTab: .library) == .space(project))
    precondition(RootNavigation.scope(tab: .library, path: projectPath, detailMeetingID: otherMeeting, detailTab: .projects) == .space(project))
    precondition(RootNavigation.scope(tab: .projects, path: projectPath + [.meeting(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.scope(tab: .projects, path: projectPath + [.transcript(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.projectID(in: projectPath + [.meeting(meeting)]) == nil)
    precondition(RootNavigation.projectID(in: [.sharedProject("team")]) == nil)
    // A root has no project; nothing survives a pop.
    precondition(RootNavigation.projectID(in: []) == nil)
    precondition(RootNavigation.projectID(in: [.projectSources(project)]) == project)
    precondition(RootNavigation.projectID(in: [.projectSources(nil)]) == nil)
    precondition(RootNavigation.scope(tab: .projects, path: [.projectSources(project)], detailMeetingID: nil) == .space(project))
    precondition(RootNavigation.scope(tab: .projects, path: [.projectSources(nil)], detailMeetingID: nil) == .global)
    for tab in [RootTab.projects, .library] {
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
    precondition(!RootNavigation.searchCoversScreen(tab: .projects, path: [], isSearching: false, isSelectingFiles: true))
    precondition(!RootNavigation.searchCoversScreen(tab: .askAI, path: [], isSearching: true, isSelectingFiles: true))
    let documentPath = projectPath + [.document(UUID())]
    precondition(RootNavigation.projectID(in: documentPath) == nil)
    precondition(!RootNavigation.showsPrimaryTabs(in: documentPath))
    precondition(RootNavigation.scope(tab: .projects, path: documentPath, detailMeetingID: nil) == .space(project))
    precondition(RootNavigation.scope(tab: .library, path: [.documents, .document(UUID())], detailMeetingID: nil) == .global)
    precondition(RootNavigation.scope(tab: .library, path: [], detailMeetingID: nil) == .global)
    precondition(RootNavigation.scope(tab: .library, path: [.meeting(meeting)], detailMeetingID: nil) == .file(meeting))
    precondition(RootNavigation.scope(tab: .askAI, path: projectPath, detailMeetingID: meeting) == .global)
    precondition(RootNavigation.scope(tab: .projects, path: [], detailMeetingID: otherMeeting) == .global)
    precondition(RootNavigation.scope(tab: .projects, path: projectPath, detailMeetingID: meeting, detailTab: .projects) == .file(meeting))
    precondition(RootNavigation.scope(tab: .askAI, path: [], detailMeetingID: meeting, detailTab: .askAI) == .file(meeting))
    for tab in [RootTab.library, .projects] {
      precondition(RootNavigation.offersCapture(tab: tab, path: []))
      precondition(RootNavigation.offersCapture(tab: tab, path: [.space(project)]))
      for path: [LibraryRoute] in [[.tasks], [.documents], [.people], [.person(UUID())],
        [.document(UUID())], [.meeting(meeting)], [.transcript(meeting)],
        [.sharedProject("team")], [.space(project), .projectTasks(project)]] {
        precondition(!RootNavigation.offersCapture(tab: tab, path: path))
      }
    }
    precondition(!RootNavigation.offersCapture(tab: .askAI, path: []))
    print("RootNavigationChecks: passed (library/projects/AI tabs, legacy IDs, isolated stacks, recording destination, AI scopes)")
  }
}
