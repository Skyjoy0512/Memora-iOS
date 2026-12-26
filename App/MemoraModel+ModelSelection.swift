import Foundation

extension MemoraModel {
  var summaryConfigurationIdentity: [UUID] {
    [summaryConfigurationRevision, registeredLLMs.revision]
  }

  /// The AI used by default, before per-function overrides. Settings marks
  /// follow this so a separate Ask AI choice never moves the usual-AI mark.
  var defaultAIConfiguration: (engine: AIEngine, llm: LLMSelection) {
    if let registered = registeredLLMs.selectedModel {
      return (.cloud, registered.selection)
    }
    return settingsAIConfiguration
  }

  /// Capture once per question so changing the menu cannot reroute an answer
  /// already in flight. Auto follows the explicit settings engine policy.
  var askAIConfiguration: (engine: AIEngine, llm: LLMSelection) {
    if let configured = featureAIConfiguration(.askAI) {
      return configured
    }
    return defaultAIConfiguration
  }

  /// A registered model chosen for one feature, or nil when the feature follows
  /// the standard engine. Deleted registrations fall back automatically.
  func featureAIConfiguration(_ function: AIFunction) -> (engine: AIEngine, llm: LLMSelection)? {
    guard let registered = FeatureAIModelStore.shared.model(for: function, in: registeredLLMs.models) else {
      return nil
    }
    return (.cloud, registered.selection)
  }

  /// The engine chosen in settings, as requests run it: Memora Intelligence
  /// is the cloud path pointed at Memora's server with Memora's token, so the
  /// engines downstream need no case of their own for it.
  var settingsAIConfiguration: (engine: AIEngine, llm: LLMSelection) {
    aiEngine == .memora ? (.cloud, MemoraIntelligence.selection) : (aiEngine, aiSelection)
  }

  var askAIModelName: String {
    registeredLLMs.selectedModel?.name ?? "Auto"
  }

  /// The summary sheet starts on the model Ask AI is using, so a model
  /// registered and chosen there writes summaries too.
  var defaultSummaryEngineChoice: SummaryEngineChoice {
    if let id = FeatureAIModelStore.shared.choice(for: .meetingSummary),
       registeredLLMs.models.contains(where: { $0.id == id }) {
      return .registered(id)
    }
    return registeredLLMs.selectedModel.map { .registered($0.id) } ?? .settings
  }

  func summaryConfiguration(for choice: SummaryEngineChoice) -> (engine: AIEngine, llm: LLMSelection) {
    switch choice {
    case .settings:
      if let configured = featureAIConfiguration(.meetingSummary) { return configured }
      return settingsAIConfiguration
    case .onDevice:
      return (.foundation, aiSelection)
    case .registered(let id):
      guard let model = registeredLLMs.models.first(where: { $0.id == id }) else {
        return settingsAIConfiguration
      }
      return (.cloud, model.selection)
    }
  }
}
