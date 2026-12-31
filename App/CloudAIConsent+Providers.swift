import Foundation

extension CloudAICompany {
  static func llm(_ provider: LLMProvider) -> Self {
    switch provider {
    case .openAI: .openAI
    case .anthropic: .anthropic
    case .google: .google
    case .deepSeek: .deepSeek
    case .moonshot: .moonshot
    case .xAI: .xAI
    case .mistral: .mistral
    case .qwen: .qwen
    case .openRouter: .openRouter
    case .openCode, .openCodeGo: .openCode
    }
  }

  static func selection(_ llm: LLMSelection) -> Self {
    llm.isMemoraIntelligence ? .memora : .llm(llm.provider)
  }
}

extension CloudAIConsentGate {
  static func isGranted(selection: LLMSelection) -> Bool {
    if selection.isBridge { return true }
    return isGranted(company: .selection(selection))
  }

  static func ensureConsent(entry: CloudAIEntry, selection: LLMSelection) async -> Bool {
    if selection.isBridge { return true }
    return await ensureConsent(entry: entry, company: .selection(selection),
                               content: CloudAIConsentContent.forEntry(entry))
  }
}
