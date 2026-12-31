import Foundation
import Observation

@MainActor
@Observable
final class RegisteredLLMStore {
  private(set) var models: [RegisteredLLM]
  private(set) var selectedID: UUID?
  private(set) var revision = UUID()
  @ObservationIgnored private var defaults: UserDefaults
  private static let modelsKey = "memora.registeredLLMs"
  private static let selectionKey = "memora.askAI.registeredModel"

  var selectedModel: RegisteredLLM? {
    models.first { $0.id == selectedID }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let data = defaults.data(forKey: Self.modelsKey) {
      models = (try? JSONDecoder().decode([RegisteredLLM].self, from: data)) ?? []
    } else {
      // Migrate explicit choices only; a provider's entire catalog is not a
      // list of models the person registered.
      models = LLMProvider.allCases.compactMap { provider in
        guard let id = defaults.string(forKey: "memora.aiModel.\(provider.rawValue)"),
              !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return RegisteredLLM(
          provider: provider, modelID: id,
          name: provider.suggestedModels.first { $0.id == id }?.name ?? id
        )
      }
      if let data = try? JSONEncoder().encode(models) {
        defaults.set(data, forKey: Self.modelsKey)
      }
    }
    let saved = defaults.string(forKey: Self.selectionKey).flatMap(UUID.init(uuidString:))
    selectedID = models.contains { $0.id == saved } ? saved : nil
  }

  func select(_ id: UUID?) {
    revision = UUID()
    selectedID = models.contains { $0.id == id } ? id : nil
    defaults.set(selectedID?.uuidString, forKey: Self.selectionKey)
  }

  @discardableResult
  func save(_ model: RegisteredLLM) -> Bool {
    var cleaned = model
    cleaned.modelID = model.modelID.trimmingCharacters(in: .whitespacesAndNewlines)
    cleaned.name = model.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !cleaned.modelID.isEmpty else { return false }
    if cleaned.name.isEmpty { cleaned.name = cleaned.modelID }
    guard !models.contains(where: {
      $0.id != cleaned.id && $0.provider == cleaned.provider && $0.modelID == cleaned.modelID
        && $0.credentialAccount == cleaned.credentialAccount
    }) else { return false }
    if let index = models.firstIndex(where: { $0.id == cleaned.id }) {
      models[index] = cleaned
    } else {
      models.append(cleaned)
    }
    revision = UUID()
    persist()
    return true
  }

  func register(provider: LLMProvider, modelID: String, name: String) {
    guard !models.contains(where: { $0.provider == provider && $0.modelID == modelID }) else { return }
    save(RegisteredLLM(provider: provider, modelID: modelID, name: name))
  }

  /// Registers a model if needed and makes it the chosen model, so picking a
  /// service or model immediately decides what actually runs.
  ///
  /// The same model can be reached with a key or with a ChatGPT sign-in. Those
  /// are two registrations, so one is never used in place of the other.
  @discardableResult
  func registerAndSelect(provider: LLMProvider, modelID: String, name: String,
                         credentialAccount: String? = nil, supportsToolCalling: Bool = false) -> RegisteredLLM? {
    let id = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty else { return nil }
    if let existing = models.first(where: {
      $0.provider == provider && $0.modelID == id && $0.endpoint == nil && $0.credentialAccount == credentialAccount
    }) {
      select(existing.id)
      return models.first { $0.id == existing.id }
    }
    let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let model = RegisteredLLM(provider: provider, modelID: id, name: label.isEmpty ? id : label,
      credentialAccount: credentialAccount, supportsToolCalling: supportsToolCalling)
    guard save(model) else { return nil }
    select(model.id)
    return models.first { $0.id == model.id }
  }

  func removeChatGPTPlanModels() {
    for model in models where model.isChatGPTPlan { remove(model.id) }
  }

  func remove(_ id: UUID) {
    revision = UUID()
    models.removeAll { $0.id == id }
    if selectedID == id { select(nil) }
    persist()
  }

  /// Puts a deleted registration back in its old place, including restoring it
  /// as the selected model when it was selected before deletion.
  @discardableResult
  func restore(_ model: RegisteredLLM, at index: Int, selected: Bool) -> Bool {
    if models.contains(where: { $0.id == model.id }) { return true }
    models.insert(model, at: min(max(0, index), models.count))
    if selected { selectedID = model.id }
    revision = UUID()
    selectedID.map { defaults.set($0.uuidString, forKey: Self.selectionKey) }
    if selectedID == nil { defaults.removeObject(forKey: Self.selectionKey) }
    persist()
    return true
  }

  private func persist() {
    guard let data = try? JSONEncoder().encode(models) else { return }
    defaults.set(data, forKey: Self.modelsKey)
  }
}
