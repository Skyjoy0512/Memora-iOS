import Foundation

extension SummaryPresentation {
  /// Binds every reference to the stored transcript and drops whatever cannot
  /// be proven from it. `resolve` turns the model's short ID into the stored one.
  func validated(transcript: [TranscriptSegment], resolve: (String) -> UUID?) -> SummaryPresentation? {
    func bound(_ item: SummaryView.Item) -> SummaryView.Item {
      var item = item
      item.sourceSegmentID = item.sourceSegmentID.flatMap(resolve)?.uuidString
      return item
    }
    var result = SummaryPresentation()
    result.sceneID = sceneID.flatMap { SummarySceneGuide.guide(id: $0)?.id }
    let boundViews = views.prefix(12).map { view -> SummaryView in
      var view = view
      view.items = view.items.map(bound)
      return view
    }
    let boundFigures = figures.prefix(24).map(bound)
    let used = Set((boundViews.flatMap(\.items) + boundFigures).compactMap(\.sourceSegmentID))
    let sources = transcript.filter { used.contains($0.id.uuidString) }
      .map { SummaryViewValidator.Source(id: $0.id.uuidString, text: $0.text) }
    result.views = SummaryViewValidator.accepted(boundViews, sources: sources)
    result.figures = Self.accepted(boundFigures, sources: sources)

    let said = Set(SummaryViewValidator.figures(SummaryViewValidator.normalized(transcript.map(\.text).joined(separator: "\n"))))
    func sentence(_ text: String?, limit: Int) -> String? {
      guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= limit,
            !text.contains("\n"),
            SummaryViewValidator.figures(SummaryViewValidator.normalized(text)).allSatisfy(said.contains) else { return nil }
      return text
    }
    // A picture that passed already has a proven title, so it can carry the cover.
    result.line = sentence(line, limit: Self.lineLimit) ?? result.views.first?.title
    let note = sentence(self.note, limit: Self.noteLimit)
    result.note = note == result.line ? nil : note
    return result.isEmpty ? nil : result
  }

  private static func accepted(_ figures: [SummaryView.Item], sources: [SummaryViewValidator.Source]) -> [SummaryView.Item] {
    let byID = Dictionary(sources.map { ($0.id, SummaryViewValidator.normalized($0.text)) }, uniquingKeysWith: { first, _ in first })
    var labels = Set<String>()
    return figures.filter { item in
      guard let label = item.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty,
            label.count <= SummaryView.labelLimit,
            let value = item.value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty, value.count <= 14,
            let id = item.sourceSegmentID, let text = byID[id],
            let quote = item.quote.map(SummaryViewValidator.normalized), quote.count >= 2, text.contains(quote) else { return false }
      let shown = SummaryViewValidator.figures(SummaryViewValidator.normalized(value))
      let said = Set(SummaryViewValidator.figures(text))
      return !shown.isEmpty && shown.allSatisfy(said.contains) && labels.insert(label).inserted
    }.prefix(maximumFigures).map { $0 }
  }
}
