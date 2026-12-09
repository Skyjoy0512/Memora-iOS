import Foundation

extension MemoraModel {
  var activeNavigationPath: [LibraryRoute] {
    RootNavigation.path(tab: selectedTab, projects: projectsPath, library: libraryPath)
  }

  /// Pushes a route on the stack the person is looking at. A route opened from
  /// a project stays in Projects; one opened from the Library stays there.
  func push(_ route: LibraryRoute) {
    switch selectedTab {
    case .projects:
      projectsPath.append(route)
    case .library:
      libraryPath.append(route)
    case .askAI:
      // Ask AI is a single conversation surface; a source it opens is reading
      // material, so it belongs to the Library's stack.
      libraryPath.append(route)
    }
  }

  func openProjects() {
    isSearchActive = false
    selectedTab = .projects
    projectsPath = []
  }

  func openProject(_ id: UUID) {
    guard space(id: id) != nil else { return }
    isSearchActive = false
    selectedTab = .projects
    projectsPath = [.space(id)]
    noteProjectUsed(id)
  }

  func openSharedProject(_ id: String) {
    isSearchActive = false
    selectedTab = .projects
    projectsPath = [.sharedProject(id)]
  }

  func openTask(_ id: UUID) {
    isSearchActive = false
    pendingTaskEditID = id
    selectedTab = .library
    libraryPath = [.tasks]
  }

  func openSavedMeeting(_ id: UUID) {
    isSearchActive = false
    if let projectID = meeting(id: id)?.spaceID, space(id: projectID) != nil {
      openProject(projectID)
      projectsPath.append(.meeting(id))
    } else {
      selectedTab = .library
      libraryPath = [.meeting(id)]
    }
  }
}
