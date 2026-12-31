import Foundation

enum SummaryTemplateSelector {
  static func candidateIDs(fallbackID: String, contentID: String?, recommendedIDs: [String],
                           genericIDs: [String], availableIDs: Set<String>, limit: Int = 8) -> [String] {
    var seen: Set<String> = []
    return ([fallbackID] + genericIDs + [contentID].compactMap { $0 } + recommendedIDs)
      .filter { availableIDs.contains($0) && seen.insert($0).inserted }.prefix(max(5, min(limit, 8))).map { $0 }
  }

  static func preferredTemplateID(explicitID: String?, recommendedIDs: [String],
                                  availableIDs: Set<String>, fallbackID: String) -> String {
    if let explicitID {
      return availableIDs.contains(explicitID) ? explicitID : fallbackID
    }
    return recommendedIDs.first(where: availableIDs.contains) ?? fallbackID
  }

  /// The template a transcript points at most clearly, or nil when nothing is
  /// clearly ahead. Only an ordering hint: the summary reads the text and picks.
  static func contentTemplateID(_ text: String) -> String? {
    SummarySceneClassifier.leading(text)
  }
}
