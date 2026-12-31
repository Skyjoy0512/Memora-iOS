import Foundation
import UIKit

/// A plain-text summary of a meeting for the system share sheet — Messages,
/// Mail, Notion, or anything else the person has.
enum MeetingShareText {
  static func make(meeting: Meeting, tasks: [MemoraTask]) -> String {
    var lines: [String] = [
      meeting.datedListTitle,
      "\(meeting.recordingDate.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ja_JP")))) · \(MemoraFormat.duration(meeting.duration))"
    ]

    let body = summary(meeting: meeting, tasks: tasks)
    if !body.isEmpty { lines.append(contentsOf: ["", body]) }

    // A `memora://` link only resolves on the device that holds the record, so
    // it is not added to shared text as if others could open it.

    lines.append(contentsOf: ["", "Memora で共有"])
    return lines.joined(separator: "\n")
  }

  /// The summary with the lists that are kept beside it.
  static func summary(meeting: Meeting, tasks: [MemoraTask]) -> String {
    var lines: [String] = []

    if !meeting.summary.isEmpty {
      lines.append(contentsOf: ["", meeting.summary])
    }

    let decisions = SummaryContentProjection.supplements(meeting.decisions, markdown: meeting.summary)
    if !decisions.isEmpty {
      lines.append(contentsOf: ["", "決まったこと"])
      lines.append(contentsOf: decisions.map { "・\($0)" })
    }

    let meetingTasks = tasks.filter { $0.meetingID == meeting.id }
    if !meetingTasks.isEmpty {
      lines.append(contentsOf: ["", "タスク（現在の状態）"])
      lines.append(contentsOf: meetingTasks.map { task in
        let state = task.isCompleted ? "完了" : "未完了"
        guard let assignee = task.assignee, !assignee.isEmpty else { return "・[\(state)] \(task.title)" }
        return "・[\(state)] \(task.title)（\(assignee)）"
      })
    }

    let questions = SummaryContentProjection.supplements(meeting.openQuestions, markdown: meeting.summary)
    if !questions.isEmpty {
      lines.append(contentsOf: ["", "まだ決まっていないこと"])
      lines.append(contentsOf: questions.map { "・\($0)" })
    }

    return lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
  }
}


/// Carries the dated note name as the mail subject while the readable text
/// stays the shared item.
final class MeetingShareItem: NSObject, UIActivityItemSource {
  let meeting: Meeting
  let text: String

  init(meeting: Meeting, text: String) {
    self.meeting = meeting
    self.text = text
  }

  func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { text }

  func activityViewController(_ controller: UIActivityViewController,
                              itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
    text
  }

  func activityViewController(_ controller: UIActivityViewController,
                              subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
    meeting.datedListTitle
  }
}
