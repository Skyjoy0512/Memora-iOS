import Foundation

/// One subject followed through the notes of the same meeting: today's answer
/// large, the earlier ones small. A note where the subject did not change is
/// not listed.
struct NoteTopicTrail: Identifiable, Equatable, Sendable {
  struct Step: Equatable, Sendable {
    var meetingID: UUID
    var date: Date
    var view: SummaryView
  }

  var topic: String
  /// Newest first.
  var steps: [Step]
  var id: String { NoteContinuation.key(topic) }
  var latest: Step { steps[0] }

  /// Notes in any order. Only pictures with a named subject can be followed.
  static func make(_ notes: [(id: UUID, date: Date, views: [SummaryView])]) -> [NoteTopicTrail] {
    var trails: [NoteTopicTrail] = []
    for note in notes.sorted(by: { $0.date > $1.date }) {
      for view in note.views {
        guard let topic = view.topic, !NoteContinuation.key(topic).isEmpty else { continue }
        let step = Step(meetingID: note.id, date: note.date, view: view)
        if let index = trails.firstIndex(where: { NoteContinuation.isSame($0.topic, topic) }) {
          // The same sentence twice is not a change.
          if trails[index].steps.last?.view.title != view.title { trails[index].steps.append(step) }
        } else {
          trails.append(NoteTopicTrail(topic: topic, steps: [step]))
        }
      }
    }
    return trails
  }
}
