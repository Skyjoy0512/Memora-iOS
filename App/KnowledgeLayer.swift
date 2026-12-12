import Foundation

/// Constants shared by the Intelligence Layer. The version is stored with every
/// job and evidence row; changing how extraction reads an original means raising
/// it so old rows are not mistaken for the new output.
enum KnowledgeLayer {
  /// Raised when the extracted output changes shape: 4 adds the semantic pass,
  /// unioned source ids and the protected-value rule.
  static let extractionVersion = 4
  static let maximumCandidatesPerExtraction = 120
  static let maximumReviewCandidates = 500
}
