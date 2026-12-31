import Foundation

extension MeetingBrief {
  /// What to remember before the next meeting, in at most three short lines:
  /// where it ended, what is still open, and what the person said they would do.
  func homeLines(ownTasks: [MemoraTask]) -> [String] {
    var lines: [String] = []
    let cover = lastMeeting.activeSummaryVersion?.presentation?.line
    if let ended = [cover, decisions.first].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
      lines.append(ended)
    }
    let open = (currentOpenQuestions.isEmpty ? openQuestions : currentOpenQuestions).prefix(2)
    if !open.isEmpty { lines.append("まだ：" + open.joined(separator: "、")) }
    let own = Set(ownTasks.map(\.id))
    if let task = openTasks.first(where: { own.contains($0.id) }) { lines.append("自分の宿題：" + task.title) }
    return lines
  }
}
