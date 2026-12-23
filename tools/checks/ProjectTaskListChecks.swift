import Foundation

@main
struct ProjectTaskListChecks {
  static func main() {
    let first = UUID(), second = UUID(), moved = UUID()
    let own = MemoraTask(id: UUID(), title: "自分の担当", meetingID: first, isCompleted: false, ownedByMe: true)
    let other = MemoraTask(id: UUID(), title: "別の担当", meetingID: first, assignee: "田中", isCompleted: false, ownedByMe: false)
    let unknownOwner = MemoraTask(id: UUID(), title: "担当未定", meetingID: second, isCompleted: false)
    let completed = MemoraTask(id: UUID(), title: "完了済み", meetingID: second, isCompleted: true)
    let outside = MemoraTask(id: UUID(), title: "別プロジェクト", meetingID: moved, isCompleted: false, ownedByMe: true)
    let global = MemoraTask(id: UUID(), title: "全体の自分のタスク", isCompleted: false, ownedByMe: true)
    let inputs = [global, own, outside, other, completed, unknownOwner]
    let records: Set<UUID> = [first, second]
    precondition(ProjectTaskList.select(from: inputs, recordIDs: records) == [own, other, unknownOwner])
    precondition(ProjectTaskList.select(from: inputs, recordIDs: records, includeCompleted: true) == [own, other, completed, unknownOwner])
    precondition(ProjectTaskList.select(from: inputs, recordIDs: []).isEmpty)
    precondition(ProjectTaskList.select(from: inputs, recordIDs: [second]) == [unknownOwner])
    precondition(ProjectTaskList.select(from: inputs, recordIDs: [first, second, moved]).contains(outside))
    var reassigned = other
    reassigned.meetingID = moved
    precondition(ProjectTaskList.select(from: [own, reassigned], recordIDs: records) == [own])
    var done = own
    done.isCompleted = true
    precondition(ProjectTaskList.select(from: [done], recordIDs: records).isEmpty)
    precondition(ProjectTaskList.select(from: [done], recordIDs: records, includeCompleted: true) == [done])

    // A folder's task scope includes records filed in additional folders and
    // in descendant folders, and each task is counted once even when a record
    // references both the folder and its child.
    let projectFolder = UUID(), childFolder = UUID(), otherFolder = UUID(), outsideFolder = UUID()
    let inProject = ProjectTaskList.Record(id: UUID(), spaceID: projectFolder, folderIDs: [projectFolder])
    let referenced = ProjectTaskList.Record(id: UUID(), spaceID: otherFolder, folderIDs: [otherFolder, projectFolder])
    let inChild = ProjectTaskList.Record(id: UUID(), spaceID: childFolder, folderIDs: [childFolder, projectFolder])
    let unrelated = ProjectTaskList.Record(id: UUID(), spaceID: outsideFolder, folderIDs: [outsideFolder])
    let projectRecords = ProjectTaskList.recordIDs(
      projectID: projectFolder, descendantFolderIDs: [projectFolder, childFolder],
      records: [inProject, referenced, inChild, unrelated])
    precondition(projectRecords == Set([inProject.id, referenced.id, inChild.id]))
    let projectTask = MemoraTask(id: UUID(), title: "親フォルダ", meetingID: inProject.id, isCompleted: false)
    let referencedTask = MemoraTask(id: UUID(), title: "追加フォルダ", meetingID: referenced.id, isCompleted: false)
    let childTask = MemoraTask(id: UUID(), title: "サブフォルダ", meetingID: inChild.id, isCompleted: false)
    let unrelatedTask = MemoraTask(id: UUID(), title: "無関係", meetingID: unrelated.id, isCompleted: false)
    let projectSelection: [MemoraTask] = ProjectTaskList.select(
      from: [projectTask, referencedTask, childTask, unrelatedTask], recordIDs: projectRecords)
    precondition(projectSelection == [projectTask, referencedTask, childTask])
    precondition(Set(projectSelection.map { $0.id }).count == projectSelection.count)
    let childOnly = ProjectTaskList.recordIDs(
      projectID: childFolder, descendantFolderIDs: [childFolder],
      records: [inProject, referenced, inChild, unrelated])
    precondition(childOnly == Set([inChild.id]))
    print("ProjectTaskListChecks: passed (all assignees, completion, current membership/move/removal, no global/orphan fallback, additional-folder and descendant-folder scope without duplicates; local fixture)")
  }
}
