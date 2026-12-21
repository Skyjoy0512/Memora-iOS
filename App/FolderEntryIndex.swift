import Foundation

/// Folder-indexed references and once-sorted ID lists for the Library and a
/// folder detail. Built once per record/folder change; rows stay referenced
/// by identity instead of copying their text.
struct FolderEntryIndex: Sendable {
  var all: [LibraryEntryRef]
  var unfiled: [LibraryEntryRef]
  var directByFolder: [UUID: [LibraryEntryRef]]
}
