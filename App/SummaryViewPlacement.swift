import Foundation

/// Decides where each picture of a summary goes. The first sits on the cover
/// when it is small enough to read there. A picture about a decision sits under
/// that decision, and the rest stand between the opening text and the lists.
struct SummaryViewPlacement: Equatable, Sendable {
  var cover: SummaryView?
  var opening: [SummaryView] = []
  /// Keyed by the decision or question the picture belongs to.
  var attached: [String: SummaryView] = [:]

  static func make(_ presentation: SummaryPresentation?, statements: [String], details: SummaryNoteDetails) -> Self {
    var result = Self()
    guard let presentation else { return result }
    var rest = presentation.views
    if let first = rest.first, fitsCover(first) {
      result.cover = first
      rest.removeFirst()
    }
    for view in rest {
      let evidence = Set(view.items.compactMap(\.sourceSegmentID))
      let home = statements.first { statement in
        result.attached[statement] == nil
          && details.entries[statement]?.sources.contains { evidence.contains($0.segmentID.uuidString) } == true
      }
      if let home, isSmall(view) { result.attached[home] = view } else { result.opening.append(view) }
    }
    return result
  }

  /// Readable at the height of three lines, beside one line of text.
  static func fitsCover(_ view: SummaryView) -> Bool {
    switch view.kind {
    case .dateMoved, .picked, .returned: view.items.count <= 3
    case .stillOpen: view.items.count <= 2
    case .countChanged, .stopped, .personChanged, .range, .bigNumber: true
    case .split: view.items.count == 3
    case .outOf: (view.items.last?.number ?? 0) <= 10
    case .trend: view.items.count <= 4
    default: false
    }
  }

  static func isSmall(_ view: SummaryView) -> Bool {
    switch view.kind {
    case .dateMoved, .picked, .stillOpen, .countChanged, .stopped, .returned, .personChanged, .range, .outOf, .split: true
    default: false
    }
  }
}
