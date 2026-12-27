import Foundation

extension CloudAICompany {
  static func transcription(_ provider: CloudProvider) -> Self {
    switch provider {
    case .openAI: .openAI
    case .anthropic: .anthropic
    case .google: .google
    case .deepgram: .deepgram
    }
  }
}
