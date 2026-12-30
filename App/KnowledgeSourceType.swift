import Foundation

/// The kind of original a piece of evidence points at. Every derived assertion
/// must be traceable to one of these; a model-provided identifier that does not
/// resolve is refused.
enum KnowledgeSourceType: String, Codable, CaseIterable, Sendable {
  case meeting
  case document
  case source
  case task
  case person

  var label: String {
    switch self {
    case .meeting: "ノート"
    case .document: "成果物"
    case .source: "資料"
    case .task: "タスク"
    case .person: "人物"
    }
  }
}
