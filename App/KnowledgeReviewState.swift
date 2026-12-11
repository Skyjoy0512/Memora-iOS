import Foundation

/// Whether the person has looked at an extracted assertion. Kept apart from
/// `KnowledgeStatus` so an automatic reconciliation pass can never claim that
/// its own suggestion was confirmed.
enum KnowledgeReviewState: String, Codable, CaseIterable, Sendable {
  case unreviewed
  case confirmed
  case rejected

  var label: String {
    switch self {
    case .unreviewed: "確認待ち"
    case .confirmed: "確認済み"
    case .rejected: "却下"
    }
  }

  var isSettled: Bool { self != .unreviewed }
}
