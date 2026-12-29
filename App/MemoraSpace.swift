import Foundation

struct MemoraSpace: Identifiable, Hashable, Codable {
  var id: UUID
  var name: String
  var symbol: String
  /// The folder above this one. Missing on older projects, so they read as
  /// top-level folders.
  var parentFolderID: UUID? = nil
  /// Where the person put this folder among its siblings.
  var sortOrder: Int? = nil
  /// Kept in the folder row for one-tap access from the Library root.
  var isFavorite: Bool? = nil
  /// Whether the folder's chat reads its subfolders too. Missing means yes,
  /// which is the useful default for a parent folder.
  var includesSubfoldersInAI: Bool? = nil
  /// Optional so projects saved before workspace organization still decode.
  var pinnedAt: Date? = nil
  var archivedAt: Date? = nil
  /// Creation and last structural edit times. Optional so folders saved before
  /// these fields still decode; content dates come from the filed entries.
  var createdAt: Date? = nil
  var updatedAt: Date? = nil
  /// Legacy stored field kept so older folder documents and backups decode
  /// without change. Covers are no longer displayed or edited in the app.
  var coverStyle: Int? = nil
  /// The folder's surface colour (`MemoraTone` raw value). Missing on folders
  /// saved before colours; a subfolder without one follows its parent.
  var tone: String? = nil
}

extension MemoraSpace {
  /// The stored name resolved to an icon; a name this build does not know
  /// falls back to a folder instead of drawing nothing.
  var icon: MemoraIcon {
    MemoraIcon(rawValue: symbol) ?? .folder
  }
}
