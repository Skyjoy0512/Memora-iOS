import Foundation
import Observation

enum AIFunction: String, CaseIterable, Identifiable, Sendable {
  case meetingSummary
  case askAI
  case sourceSummary

  var id: String { rawValue }

  var title: String {
    switch self {
    case .meetingSummary: "議事録の要約"
    case .askAI: "Ask AI"
    case .sourceSummary: "Web・PDF・動画の要約"
    }
  }

  var detail: String {
    switch self {
    case .meetingSummary: "録音した会議の要約・再生成に使うモデル。"
    case .askAI: "Ask AIの回答に使うモデル。"
    case .sourceSummary: "取り込んだWeb、PDF、YouTubeなどの要約に使うモデル。"
    }
  }
}

/// Optional per-feature model choices. Nil means the existing standard engine
/// (or the globally selected registered model) continues to apply.
@MainActor
@Observable
final class FeatureAIModelStore {
  static let shared = FeatureAIModelStore()
  private static let key = "memora.featureAI.v1"

  private(set) var choices: [String: UUID] {
    didSet { persist() }
  }

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.key),
       let saved = try? JSONDecoder().decode([String: UUID].self, from: data) {
      choices = saved
    } else {
      choices = [:]
    }
  }

  func choice(for function: AIFunction) -> UUID? {
    choices[function.rawValue]
  }

  func set(_ id: UUID?, for function: AIFunction) {
    if let id {
      choices[function.rawValue] = id
    } else {
      choices.removeValue(forKey: function.rawValue)
    }
  }

  func model(for function: AIFunction, in models: [RegisteredLLM]) -> RegisteredLLM? {
    guard let id = choice(for: function) else { return nil }
    return models.first { $0.id == id }
  }

  private func persist() {
    if let data = try? JSONEncoder().encode(choices) {
      UserDefaults.standard.set(data, forKey: Self.key)
    }
    NotificationCenter.default.post(name: .featureAIModelsChanged, object: nil)
  }
}

extension Notification.Name {
  static let featureAIModelsChanged = Notification.Name("memora.featureAI.changed")
}
