import Foundation

/// Constants shared by the Intelligence Layer. The version is stored with every
/// job and evidence row; changing how extraction reads an original means raising
/// it so old rows are not mistaken for the new output.
enum KnowledgeLayer {
  static let extractionVersion = 1
  static let maximumCandidatesPerExtraction = 120
  static let maximumReviewCandidates = 500
}
