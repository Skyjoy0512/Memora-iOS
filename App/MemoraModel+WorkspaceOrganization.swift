import Foundation

extension MemoraModel {
  /// Pins a project in the personal workspace. Repeating the action is a no-op
  /// that leaves the stored document untouched.
  @discardableResult
  func pinSpace(_ id: UUID) -> Bool {
    updateWorkspaceSpace(id) { space in
      guard space.pinnedAt == nil else { return false }
      space.pinnedAt = Date()
      return true
    }
  }

  @discardableResult
  func unpinSpace(_ id: UUID) -> Bool {
    updateWorkspaceSpace(id) { space in
      guard space.pinnedAt != nil else { return false }
      space.pinnedAt = nil
      return true
    }
  }

  @discardableResult
  func archiveSpace(_ id: UUID) -> Bool {
    updateWorkspaceSpace(id) { space in
      guard space.archivedAt == nil else { return false }
      space.archivedAt = Date()
      return true
    }
  }

  @discardableResult
  func unarchiveSpace(_ id: UUID) -> Bool {
    updateWorkspaceSpace(id) { space in
      guard space.archivedAt != nil else { return false }
      space.archivedAt = nil
      return true
    }
  }

  /// Personal projects only. A team workspace, a restore, or a protected store
  /// must not be written over; the model keeps its previous value if the write
  /// fails.
  private func updateWorkspaceSpace(_ id: UUID, _ change: (inout MemoraSpace) -> Bool) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }) else { return false }
    var candidate = spaces
    guard change(&candidate[index]) else { return true }
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }
}
