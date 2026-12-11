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
    print("FolderReferenceChecks: passed (parent fallback, promoted references, no duplicates, files kept, source parity)")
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
}
