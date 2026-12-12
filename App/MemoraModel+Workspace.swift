import Foundation

extension MemoraModel {
  /// The workspace on screen. A remembered team that is no longer in the list
  /// falls back to the personal workspace.
  var currentWorkspace: Workspace {
    guard let currentTeamID,
          let team = teamWorkspaces.first(where: { $0.id == currentTeamID }) else {
      return .personal
    }
    return .team(team)
  }

  var workspaces: [Workspace] {
    [.personal] + teamWorkspaces.map(Workspace.team)
  }

  func selectWorkspace(_ workspace: Workspace) {
    let previousTeamID = currentTeamID
    switch workspace {
    case .personal:
      currentTeamID = nil
    case .team(let team):
      currentTeamID = team.id
    }
    guard previousTeamID != currentTeamID else { return }
    resetKnowledgeForWorkspaceChange()
  }

  /// Knowledge belongs to the workspace it was derived in. A team workspace does
  /// not read personal knowledge, and a cache built for one workspace must not
  /// answer for another. Jobs from the personal layer are not resumed in a team.
  private func resetKnowledgeForWorkspaceChange() {
    knowledgeContentRevision += 1
    knowledgeIndexRevision = -1
    knowledgeGeneration = 0
    knowledgeItems = []
    knowledgeEvidence = []
    knowledgeEvents = []
    knowledgeRelationships = []
    knowledgeJobs = []
    pendingKnowledgeMeetingIDs = []
    isKnowledgeLoaded = false
    knowledgeLoadFailed = false
    guard currentTeamID == nil else { return }
    Task { await loadKnowledge() }
  }

  /// Re-reads the person's teams. With no cloud connected the list stays empty.
  func refreshTeams() async {
    guard let teams = try? await teamBackend.teams(), teams != teamWorkspaces else { return }
    teamWorkspaces = teams
  }

  /// Creates a team and opens it. Throws with a reason the sheet shows.
  func createTeam(named name: String) async throws {
    guard hasTeamPlan else { throw TeamBackendError.requiresTeamPlan }
    let team = try await teamBackend.createTeam(named: name)
    addAndOpen(team)
  }

  /// Joins the team behind an invite code and opens it.
  func joinTeam(inviteCode: String) async throws {
    let code = inviteCode.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !code.isEmpty else { throw TeamBackendError.invalidInviteCode }
    let team = try await teamBackend.joinTeam(inviteCode: code)
    addAndOpen(team)
  }

  private func addAndOpen(_ team: TeamWorkspace) {
    if !teamWorkspaces.contains(where: { $0.id == team.id }) {
      teamWorkspaces.append(team)
    }
    let previousTeamID = currentTeamID
    currentTeamID = team.id
    if previousTeamID != currentTeamID {
      resetKnowledgeForWorkspaceChange()
    }
  }
}
