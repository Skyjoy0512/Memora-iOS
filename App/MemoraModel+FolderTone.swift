import Foundation

extension MemoraModel {
  /// Colours for folders made before colours existed. Runs once after launch;
  /// a shared or protected store is only displayed, never rewritten.
  func fillMissingFolderTones() {
    guard currentTeamID == nil, !isRestoring, !isStoreProtected else { return }
    let filled = FolderToneAssigner.filled(spaces)
    guard filled != spaces else { return }
    let saved = handlingPersistenceFailureLocally { persistNow(filled, forKey: StorageKey.spaces) }
    if saved { spaces = filled }
  }

  func tone(for space: MemoraSpace) -> MemoraTone {
    var current = space
    for _ in 0..<Self.maximumFolderDepth {
      if let stored = current.tone.flatMap(MemoraTone.init(rawValue:)) { return stored }
      guard let parentID = current.parentFolderID, let parent = self.space(id: parentID) else { break }
      current = parent
    }
    // Not saved yet (a shared folder, for example): stable for the same id.
    let order = MemoraTone.assignmentOrder
    return order[Int(current.id.uuid.15) % order.count]
  }

  func tone(forFolder id: UUID?) -> MemoraTone {
    guard let id, let space = space(id: id) else { return .suna }
    return tone(for: space)
  }

  /// The colour of a record is the colour of the folder it is filed in.
  func tone(for meeting: Meeting) -> MemoraTone {
    tone(forFolder: meeting.spaceID)
  }

  @discardableResult
  func setFolderTone(_ id: UUID, tone: MemoraTone) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = spaces.firstIndex(where: { $0.id == id }) else { return false }
    guard spaces[index].tone != tone.rawValue else { return true }
    var candidate = spaces
    candidate[index].tone = tone.rawValue
    candidate[index].updatedAt = .now
    guard persistNow(candidate, forKey: StorageKey.spaces) else { return false }
    spaces = candidate
    return true
  }
}
