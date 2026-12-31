import Foundation
import UIKit

/// A whole note as plain words, for a copy and for sending several notes at
/// once. One note on its own goes through `NoteShareSheet`, where the person
/// chooses the reader. The person's own memo is never part of this text.
@MainActor
enum MeetingShareText {
  static func make(meeting: Meeting, in model: MemoraModel) -> String {
    let share = model.summaryShare(of: meeting)
    return share.text(for: .absent, form: .mail, parts: share.startingParts(for: .absent))
  }
}

/// Carries the note's name as the mail subject while the readable text stays
/// the shared item.
final class MeetingShareItem: NSObject, UIActivityItemSource {
  let subject: String
  let text: String

  init(subject: String, text: String) {
    self.subject = subject
    self.text = text
  }

  func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { text }

  func activityViewController(_ controller: UIActivityViewController,
                              itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
    text
  }

  func activityViewController(_ controller: UIActivityViewController,
                              subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
    subject
  }
}
