import Foundation

extension Meeting {
  /// Every folder that shows this recording. The first is where it is filed;
  /// the rest are references, so the audio and transcript exist once.
  var folderIDs: [UUID] {
    ([spaceID].compactMap { $0 } + (additionalSpaceIDs ?? [])).reduce(into: [UUID]()) { result, id in
      if !result.contains(id) { result.append(id) }
    }
  }

  func referencesFolder(_ id: UUID) -> Bool {
    spaceID == id || additionalSpaceIDs?.contains(id) == true
  }

  var isFiledInAnyFolder: Bool {
    spaceID != nil || additionalSpaceIDs?.isEmpty == false
  }
}

extension MemoraDocument {
  var folderIDs: [UUID] {
    ([spaceID].compactMap { $0 } + (additionalSpaceIDs ?? [])).reduce(into: [UUID]()) { result, id in
      if !result.contains(id) { result.append(id) }
    }
  }

  func referencesFolder(_ id: UUID) -> Bool {
    spaceID == id || additionalSpaceIDs?.contains(id) == true
  }

  var isFiledInAnyFolder: Bool {
    spaceID != nil || additionalSpaceIDs?.isEmpty == false
  }
}

extension ProjectSource {
  /// Sources already keep every project that references them; this makes the
  /// folder language read the same as the other item types.
  var folderIDs: [UUID] {
    ([projectID].compactMap { $0 } + (additionalProjectIDs ?? [])).reduce(into: [UUID]()) { result, id in
      if !result.contains(id) { result.append(id) }
    }
  }

  func referencesFolder(_ id: UUID) -> Bool {
    referencesProject(id)
  }

  var isFiledInAnyFolder: Bool {
    referencesAnyProject
  }
}
