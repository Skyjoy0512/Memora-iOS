import Foundation

/// The business state of an assertion. This is separate from whether the person
/// has confirmed it (`KnowledgeReviewState`): an extracted decision can be
/// active in the record while still waiting for review.
enum KnowledgeStatus: String, Codable, CaseIterable, Sendable {
  case active
  case proposed
  case unresolved
  case resolved
  case superseded
  case withdrawn
  case disputed
  case archived

  var label: String {
    switch self {
    case .active: "有効"
    case .proposed: "提案"
    case .unresolved: "決まっていないこと"
    case .resolved: "解決"
    case .superseded: "更新済み"
    case .withdrawn: "撤回"
    case .disputed: "要確認"
    case .archived: "保管"
    }
  }

  /// Still describes the work today. Historical states stay readable but are
  /// never presented as the current value.
  var isCurrent: Bool {
    switch self {
    case .active, .unresolved, .disputed, .proposed: true
    case .resolved, .superseded, .withdrawn, .archived: false
    }
  }

  /// A person can confirm an extraction without claiming the underlying fact is
  /// final; an open question that was answered is moved, not confirmed.
  var canBeConfirmed: Bool {
    switch self {
    case .active, .proposed, .disputed: true
    case .unresolved, .resolved, .superseded, .withdrawn, .archived: false
    }
  }
}
