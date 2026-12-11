import Foundation

/// Where an item came from and how much the app trusts it. An automatic
/// extraction never overwrites a value the person confirmed.
enum KnowledgeOrigin: String, Codable, Sendable {
  case summaryExtraction
  case transcriptExtraction
  case sourceExtraction
  case userEdit
  case agentProposal
  case imported

  /// Only a person's own edit is authoritative on its own.
  var isUserAuthored: Bool { self == .userEdit }

  var label: String {
    switch self {
    case .summaryExtraction: "要約から抽出"
    case .transcriptExtraction: "文字起こしから抽出"
    case .sourceExtraction: "資料から抽出"
    case .userEdit: "本人が入力"
    case .agentProposal: "エージェントの提案"
    case .imported: "読み込み"
    }
  }
}
