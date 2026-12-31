import Foundation

/// What a summary puts in front of its text: the one sentence on the cover,
/// up to four pictures and the figures that were said. It belongs to one
/// summary version. The written summary never depends on it.
struct SummaryPresentation: Codable, Hashable, Sendable {
  static let lineLimit = 40
  static let noteLimit = 48
  static let maximumFigures = 8

  /// The scene the summary was written for, from `SummarySceneGuide`.
  var sceneID: String?
  /// The one sentence on the cover.
  var line: String?
  /// One line that explains the sentence, beside the picture.
  var note: String?
  var views: [SummaryView] = []
  /// "直す時間 — 3日". Only `label`, `value` and the evidence are used.
  var figures: [SummaryView.Item] = []

  var isEmpty: Bool { line == nil && views.isEmpty && figures.isEmpty }

  init(sceneID: String? = nil, line: String? = nil, note: String? = nil,
       views: [SummaryView] = [], figures: [SummaryView.Item] = []) {
    self.sceneID = sceneID
    self.line = line
    self.note = note
    self.views = views
    self.figures = figures
  }

  private enum CodingKeys: String, CodingKey { case sceneID, line, note, views, figures }

  /// One damaged picture never costs its neighbours, the summary or the record.
  init(from decoder: Decoder) throws {
    guard let values = try? decoder.container(keyedBy: CodingKeys.self) else { return }
    sceneID = try? values.decodeIfPresent(String.self, forKey: .sceneID)
    line = try? values.decodeIfPresent(String.self, forKey: .line)
    note = try? values.decodeIfPresent(String.self, forKey: .note)
    views = ((try? values.decode([Recoverable<SummaryView>].self, forKey: .views)) ?? []).compactMap(\.value)
    figures = ((try? values.decode([Recoverable<SummaryView.Item>].self, forKey: .figures)) ?? []).compactMap(\.value)
  }

  private struct Recoverable<Value: Decodable>: Decodable {
    var value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
  }
}
