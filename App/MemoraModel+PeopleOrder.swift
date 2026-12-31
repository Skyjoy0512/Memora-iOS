import Foundation

extension MemoraModel {
  /// Everyone in the records, most recently met first. People without a
  /// meeting keep the order they were added in.
  var peopleByLastMeeting: [Person] {
    // Each date is read once, not once per comparison.
    people.enumerated()
      .map { (offset: $0.offset, person: $0.element, date: meetings(withPerson: $0.element.id).first?.createdAt) }
      .sorted { left, right in
        switch (left.date, right.date) {
        case let (first?, second?): first == second ? left.offset < right.offset : first > second
        case (.some, nil): true
        case (nil, .some): false
        case (nil, nil): left.offset < right.offset
        }
      }
      .map(\.person)
  }
}
