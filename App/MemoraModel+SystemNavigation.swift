import Foundation

extension MemoraModel {
  /// Opens Settings at its root or one focused category. Direct backup opens
  /// the backup screen with its category as the back destination.
  func openSettings(_ category: SettingsCategory? = nil) {
    settingsPath = category.map { [.category($0)] } ?? []
    isSettingsPresented = true
  }

  func openBackupSettings() {
    settingsPath = [.category(.data), .backup]
    isSettingsPresented = true
  }

  func openSystemDestination(_ link: MemoraAppLink) {
    isSettingsPresented = false
    isAuthPresented = false
    isPaywallPresented = false
    isSearchActive = false
    isFileSelectionActive = false
    switch link {
    case .askAI:
      selectedTab = .askAI
      composerFocusRequest = UUID()
    case .journal:
      // The journal left the main tabs. Its records stay readable in the
      // archive, and no new journal entry is created from here.
      selectedTab = .library
      libraryPath = [.journalArchive]
    case .tasks:
      selectedTab = .library; libraryPath = [.tasks]; systemTaskFilterToday = false
    case .todayTasks:
      selectedTab = .library; libraryPath = [.tasks]; systemTaskFilterToday = true
    case .newMemo:
      selectedTab = .library; libraryPath = []
      sourceAddProjectID = nil
      sourceAddAsMemo = true
      isSourceAddPresented = true
    case .projects: openProjects()
    case .project(let id): openProject(id)
    }
  }
}
