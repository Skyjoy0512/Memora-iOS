import Foundation

/// Deleting a folder must never delete its files. Records, documents and
/// sources hand their contents to the deleted folder's parent, keep every other
/// folder reference, and fall back to unfiled only when there is nowhere to go.
@main
struct FolderReferenceChecks {
  static func main() {
    checkRule()
    checkMeeting()
    checkDocument()
    checkSource()
    checkFilingPlan()
    print("FolderReferenceChecks: passed (parent fallback, promoted references, no duplicates, files kept, source parity, mixed atomic filing plan)")
  }

  static func checkRule() {
    let parent = UUID()
    let other = UUID()
    let removed = UUID()

    var references = FolderReferences(canonical: removed, additional: [other])
    references.remove(removed, fallback: parent)
    precondition(references.canonical == parent)
    precondition(references.additional == [other], "deleting the canonical folder lost another reference")

    references = FolderReferences(canonical: parent, additional: [other, removed])
    references.remove(removed, fallback: parent)
    precondition(references.canonical == parent)
    precondition(references.additional == [other], "the fallback folder was duplicated")

    references = FolderReferences(canonical: removed, additional: [other])
    references.remove(removed)
    precondition(references.canonical == other && references.additional.isEmpty,
                 "unlinking the canonical folder did not promote the remaining one")

    references = FolderReferences(canonical: removed, additional: [])
    references.remove(removed)
    precondition(references.isEmpty, "the last folder reference did not become unfiled")

    references = FolderReferences(canonical: parent, additional: [other])
    references.remove(removed, fallback: parent)
    precondition(references.all == [parent, other], "removing an unrelated folder changed the membership")

    let duplicate = FolderReferences(canonical: parent, additional: [parent, other, other])
    precondition(duplicate.all == [parent, other], "duplicate references were kept")

    var onlyLinked = FolderReferences(canonical: nil, additional: [other])
    onlyLinked.remove(removed)
    precondition(onlyLinked.all == [other], "a linked-only item lost its folder")
  }

  static func checkMeeting() {
    let parent = UUID()
    let other = UUID()
    let removed = UUID()
    var meeting = Meeting(spaceID: removed, additionalSpaceIDs: [other], libraryVisibility: .projectOnly)
    meeting.removeFolderReference(removed, fallback: parent)
    precondition(meeting.spaceID == parent && meeting.additionalSpaceIDs == [other])
    precondition(meeting.folderIDs == [parent, other], "the record left a folder it still belongs to")

    var projectOnly = Meeting(spaceID: removed, additionalSpaceIDs: nil, libraryVisibility: .projectOnly)
    projectOnly.removeFolderReference(removed, fallback: nil)
    precondition(projectOnly.spaceID == nil && projectOnly.additionalSpaceIDs == nil)
    precondition(projectOnly.libraryVisibility == .visible,
                 "a project-only record with no folder left became unreachable")

    var unfiled = Meeting(spaceID: nil, additionalSpaceIDs: nil, libraryVisibility: .visible)
    unfiled.removeFolderReference(removed, fallback: parent)
    precondition(unfiled.spaceID == nil, "removing a folder filed an unfiled record")
  }

  static func checkDocument() {
    let parent = UUID()
    let removed = UUID()
    var document = MemoraDocument(spaceID: removed, additionalSpaceIDs: [parent], libraryVisibility: .projectOnly)
    document.removeFolderReference(removed, fallback: parent)
    precondition(document.spaceID == parent && document.additionalSpaceIDs == nil,
                 "the parent fallback was also kept as a second reference")
    precondition(document.folderIDs == [parent])
  }

  static func checkSource() {
    let parent = UUID()
    let other = UUID()
    let removed = UUID()
    var source = ProjectSource(projectID: removed, additionalProjectIDs: [other], libraryVisibility: .projectOnly)
    precondition(source.referencesProject(removed))
    source.removeFolderReference(removed, fallback: parent)
    precondition(source.projectID == parent, "a source did not follow the same parent rule as a record")
    precondition(source.additionalProjectIDs == [other])
    precondition(source.folderIDs == [parent, other], "the source lost a folder it still belongs to")

    var linked = ProjectSource(projectID: other, additionalProjectIDs: [removed], libraryVisibility: .projectOnly)
    linked.removeFolderReference(removed, fallback: parent)
    precondition(linked.projectID == other && linked.additionalProjectIDs == nil,
                 "removing a linked folder changed the canonical owner")

    var orphan = ProjectSource(projectID: removed, additionalProjectIDs: nil, libraryVisibility: .projectOnly)
    orphan.removeFolderReference(removed, fallback: nil)
    precondition(orphan.projectID == nil && !orphan.referencesAnyProject)
    precondition(orphan.libraryVisibility == .visible, "an orphaned source stayed project-only")

    var untouched = ProjectSource(projectID: other, additionalProjectIDs: nil, libraryVisibility: .visible)
    untouched.removeFolderReference(removed, fallback: parent)
    precondition(untouched.projectID == other, "an unrelated source moved")
  }

  static func checkFilingPlan() {
    let first = MemoraSpace()
    let second = MemoraSpace()
    let other = MemoraSpace()
    let missing = UUID()
    let now = Date(timeIntervalSince1970: 9_000)
    let old = Date(timeIntervalSince1970: 10)
    let meeting = Meeting(spaceID: first.id, additionalSpaceIDs: [second.id], libraryVisibility: .projectOnly, updatedAt: old)
    let linkedOnly = Meeting(spaceID: nil, additionalSpaceIDs: [first.id], libraryVisibility: .projectOnly, updatedAt: old)
    let document = MemoraDocument(spaceID: second.id, additionalSpaceIDs: [first.id], libraryVisibility: .projectOnly, updatedAt: old)
    let source = ProjectSource(projectID: first.id, additionalProjectIDs: [second.id], libraryVisibility: .projectOnly, updatedAt: old)
    let untouched = Meeting(spaceID: other.id, additionalSpaceIDs: nil, libraryVisibility: .visible, updatedAt: old)
    var spaces = [first, second, other]
    let nowSpaces = spaces
    spaces = nowSpaces

    func plan(_ action: FolderFilingPlan.Action, meetings: Set<UUID> = [], documents: Set<UUID> = [],
              sources: Set<UUID> = [], targetSpaces: [MemoraSpace]? = nil) -> FolderFilingPlan? {
      FolderFilingPlan(meetingIDs: meetings, documentIDs: documents, sourceIDs: sources, action: action,
        meetings: [meeting, linkedOnly, untouched], documents: [document], projectSources: [source],
        spaces: targetSpaces ?? spaces, now: now)
    }

    // Every record type moves to the chosen folder only: extra references are
    // dropped, while unselected records keep both their folders and timestamp.
    let moved = plan(.move(second.id), meetings: [meeting.id, linkedOnly.id],
                     documents: [document.id], sources: [source.id])!
    precondition(moved.hasChanges)
    precondition(moved.changedMeetingIDs == Set([meeting.id, linkedOnly.id]))
    precondition(moved.changedDocumentIDs == Set([document.id]))
    precondition(moved.changedSourceIDs == Set([source.id]))
    let movedMeeting = moved.meetings.first { $0.id == meeting.id }!
    precondition(movedMeeting.spaceID == second.id && movedMeeting.additionalSpaceIDs == nil)
    precondition(movedMeeting.updatedAt == now)
    let movedLinked = moved.meetings.first { $0.id == linkedOnly.id }!
    precondition(movedLinked.spaceID == second.id && movedLinked.additionalSpaceIDs == nil)
    let movedDocument = moved.documents[0]
    precondition(movedDocument.spaceID == second.id && movedDocument.additionalSpaceIDs == nil)
    let movedSource = moved.projectSources[0]
    precondition(movedSource.projectID == second.id && movedSource.additionalProjectIDs == nil)
    precondition(moved.meetings.first { $0.id == untouched.id } == untouched)

    // Unfiled clears every reference and makes project-only items visible in
    // the Library, without touching records already outside the selection.
    let unfiled = plan(.move(nil), meetings: [meeting.id, linkedOnly.id],
                       documents: [document.id], sources: [source.id])!
    precondition(unfiled.meetings.first { $0.id == meeting.id }?.spaceID == nil)
    precondition(unfiled.meetings.first { $0.id == meeting.id }?.additionalSpaceIDs == nil)
    precondition(unfiled.meetings.first { $0.id == meeting.id }?.libraryVisibility == .visible)
    precondition(unfiled.meetings.first { $0.id == linkedOnly.id }?.additionalSpaceIDs == nil)
    precondition(unfiled.meetings.first { $0.id == linkedOnly.id }?.libraryVisibility == .visible)
    precondition(unfiled.documents[0].spaceID == nil && unfiled.documents[0].additionalSpaceIDs == nil)
    precondition(unfiled.documents[0].libraryVisibility == .visible)
    precondition(unfiled.projectSources[0].projectID == nil && unfiled.projectSources[0].additionalProjectIDs == nil)
    precondition(unfiled.projectSources[0].libraryVisibility == .visible)

    // Removing one folder reference promotes another reference, leaves every
    // other type intact, and only touches records that cited that folder.
    let removed = plan(.remove(first.id), meetings: [meeting.id, linkedOnly.id],
                       documents: [document.id], sources: [source.id])!
    let removedMeeting = removed.meetings.first { $0.id == meeting.id }!
    precondition(removedMeeting.spaceID == second.id && removedMeeting.additionalSpaceIDs == nil)
    let removedLinked = removed.meetings.first { $0.id == linkedOnly.id }!
    precondition(removedLinked.spaceID == nil && removedLinked.additionalSpaceIDs == nil)
    precondition(removedLinked.libraryVisibility == .visible)
    precondition(removed.documents[0].spaceID == second.id && removed.documents[0].additionalSpaceIDs == nil)
    precondition(removed.projectSources[0].projectID == second.id && removed.projectSources[0].additionalProjectIDs == nil)
    let unaffectedRemoval = plan(.remove(other.id), meetings: [meeting.id])!
    precondition(!unaffectedRemoval.hasChanges)
    precondition(unaffectedRemoval.meetings.first { $0.id == meeting.id } == meeting)

    // Repeating a move to the current sole folder is a successful no-op.
    let single = Meeting(spaceID: first.id, additionalSpaceIDs: nil, libraryVisibility: .visible, updatedAt: old)
    let noop = FolderFilingPlan(meetingIDs: [single.id], documentIDs: [], sourceIDs: [],
      action: .move(first.id), meetings: [single], documents: [], projectSources: [], spaces: spaces, now: now)!
    precondition(!noop.hasChanges && noop.meetings == [single])

    // Invalid destinations, missing selections or any stale target reject the
    // whole plan before a single collection is changed.
    precondition(plan(.move(missing), meetings: [meeting.id]) == nil)
    precondition(plan(.remove(missing), meetings: [meeting.id]) == nil)
    precondition(plan(.move(second.id), meetings: [meeting.id, UUID()]) == nil)
    precondition(plan(.move(second.id), documents: [document.id, UUID()]) == nil)
    precondition(plan(.move(second.id), sources: [source.id, UUID()]) == nil)
    precondition(plan(.move(second.id)) == nil)
    precondition(FolderFilingPlan(meetingIDs: [], documentIDs: [], sourceIDs: [], action: .move(nil),
      meetings: [], documents: [], projectSources: [], spaces: spaces) == nil)
  }
}
