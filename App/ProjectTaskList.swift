import Foundation

enum ProjectTaskList {
  struct Record: Equatable {
    var id: UUID
    var spaceID: UUID?
    var folderIDs: [UUID]
  }

  static func recordIDs(projectID: UUID, descendantFolderIDs: Set<UUID>, records: [Record]) -> Set<UUID> {
    let scope = descendantFolderIDs.union([projectID])
    return Set(records.filter { record in
      record.spaceID == projectID || record.folderIDs.contains(where: scope.contains)
    }.map(\.id))
  }

  /// Membership comes from the project's current records, independent of who
  /// owns the task. Global and orphaned tasks never fill an empty project.
  static func select(from tasks: [MemoraTask], recordIDs: Set<UUID>, includeCompleted: Bool = false) -> [MemoraTask] {
    tasks.filter {
      $0.meetingID.map(recordIDs.contains) == true && (includeCompleted || !$0.isCompleted)
    }
  }
}
