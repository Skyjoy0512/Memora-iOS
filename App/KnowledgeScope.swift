import Foundation

/// What a knowledge question is allowed to look at. A scope is a set of
/// originals, never a set of derived rows: an item belongs to a scope only when
/// the scope holds an original that supports it. Walking from one item to the
/// next is deliberately impossible here, because that is how one shared source
/// would drag a whole other project's knowledge into a folder.
struct KnowledgeScope: Hashable, Sendable {
  enum Kind: String, Hashable, Sendable {
    /// Everything the current workspace can read.
    case global
    /// One folder and, when the folder includes its subtree for AI, its
    /// descendants.
    case folder
    /// The occurrences of one calendar series.
    case series
    /// One original the person selected.
    case source
    /// What the records hold about one person.
    case person
  }

  var kind: Kind
  /// Stable identity of the selection (a folder id, a series id, a person id).
  /// Used as a cache key and for diagnostics; never shown.
  var identifier: String
  /// Every original whose derived knowledge this scope may read.
  var sourceIDs: Set<UUID>
  /// The workspace the scope was resolved in. `nil` is the personal workspace.
  var workspaceID: String?

  static let none = KnowledgeScope(kind: .global, identifier: "none", sourceIDs: [], workspaceID: nil)

  var isEmpty: Bool { sourceIDs.isEmpty }

  /// Reading rule: at least one supporting original is inside the scope, and
  /// the item belongs to the same workspace. An item merely related to the
  /// scope is not enough.
  func allows(_ item: KnowledgeItem) -> Bool {
    guard item.workspaceID == workspaceID,
          !Set(item.sourceIDs).isDisjoint(with: sourceIDs) else { return false }
    return true
  }

  /// Writing rule: every original behind the item is inside the scope, so an
  /// automatic pass can never change a value that another project also relies
  /// on. A shared item is readable in both places but owned by neither.
  func owns(_ item: KnowledgeItem) -> Bool {
    guard item.workspaceID == workspaceID, !item.sourceIDs.isEmpty else { return false }
    return Set(item.sourceIDs).isSubset(of: sourceIDs)
  }

  func items(from items: [KnowledgeItem]) -> [KnowledgeItem] {
    guard !sourceIDs.isEmpty else { return [] }
    return items.filter(allows)
  }

  func ownedItems(from items: [KnowledgeItem]) -> [KnowledgeItem] {
    guard !sourceIDs.isEmpty else { return [] }
    return items.filter(owns)
  }

  /// Events are kept only while every original they cite is inside the scope,
  /// so a history line can never reveal another project's value.
  func allows(_ event: KnowledgeEvent, evidenceByID: [UUID: KnowledgeEvidence]) -> Bool {
    guard !event.evidenceIDs.isEmpty else { return true }
    return event.evidenceIDs.allSatisfy { id in
      guard let evidence = evidenceByID[id] else { return false }
      return sourceIDs.contains(evidence.sourceID)
    }
  }
}
