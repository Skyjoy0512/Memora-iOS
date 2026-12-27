import Foundation

/// What a knowledge item asserts. The kind decides how it is shown and which
/// state transitions make sense; it is never inferred from the wording alone.
enum KnowledgeKind: String, Codable, CaseIterable, Sendable {
  case decision
  case openQuestion
  case fact
  case risk
  case requirement
  case constraint
  case issue
  case commitment
  case proposal

  var label: String {
    switch self {
    case .decision: "決定"
    case .openQuestion: "決まっていないこと"
    case .fact: "事実"
    case .risk: "リスク"
    case .requirement: "要件"
    case .constraint: "制約"
    case .issue: "課題"
    case .commitment: "約束"
    case .proposal: "提案"
    }
  }

  /// A question stays unresolved until a later meeting or source answers it.
  var tracksOpenState: Bool { self == .openQuestion || self == .issue || self == .risk }
}
