import Foundation

enum AIQueryScope: Hashable, Sendable {
  case file(UUID)
  case space(UUID)
  case global

  func includes(recordID: UUID, projectID: UUID?) -> Bool {
    switch self {
    case .file(let id): recordID == id
    case .space(let id): projectID == id
    case .global: true
    }
  }

  /// Intersects an optional explicit source selection with the scope that can
  /// really read it. A file scope is a meeting and never includes a source.
  func includesSource(id: UUID, projectID: UUID?, selector: UUID?) -> Bool {
    switch self {
    case .global: selector == nil || selector == id
    case .space(let project): projectID == project && (selector == nil || selector == id)
    case .file: false
    }
  }

  func includesTask(parentRecordID: UUID?, recordIDs: Set<UUID>) -> Bool {
    if self == .global { return true }
    return parentRecordID.map(recordIDs.contains) ?? false
  }
}
