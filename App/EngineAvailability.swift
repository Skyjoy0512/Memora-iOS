import Foundation
import Speech
import FoundationModels

/// What an engine can actually do on this device right now. Settings and the run
/// paths both ask here, so what the screen promises and what runs cannot
/// disagree, and a missing key or unsupported language is visible before a job
/// starts rather than after it fails.
@MainActor
enum EngineAvailability {
  /// A reason an engine cannot run.
  enum Limit: Equatable {
    /// The engine needs a newer system than this device has.
    case needsNewerOS
    /// The engine does not handle the chosen language.
    case unsupportedLanguage(String)
    /// The provider needs an API key that has not been saved.
    case missingKey(String)
    /// An engine that needs a bundled model this build does not ship.
    case notBundled
    /// The engine exists but this device cannot run it; another model can.
    case deviceNotSupported
    /// This device cannot transcribe. There is no other engine to choose, so
    /// the message must not send people to settings.
    case transcriptionNotSupported
    /// Memora's own service has no server connected to this build yet.
    case serviceNotConnected

    var shortLabel: String {
      switch self {
      case .needsNewerOS: "このOSでは未対応"
      case .unsupportedLanguage(let language): "\(language)に未対応"
      case .missingKey: "APIキー未設定"
      case .notBundled: "モデル未同梱"
      case .deviceNotSupported, .transcriptionNotSupported: "このiPhoneでは未対応"
      case .serviceNotConnected: "未接続"
      }
    }

    var message: String {
      switch self {
      case .needsNewerOS:
        "この機能は新しいOSで利用できます。ソフトウェアアップデートを確認してください。"
      case .unsupportedLanguage(let language):
        "選んだ文字起こしは\(language)に対応していません。設定の「文字起こし」で言語を変えてください。"
      case .missingKey(let feature):
        "\(feature)のAPIキーが設定されていません。設定から入力してください。"
      case .notBundled:
        "このモデルはまだアプリに入っていません。設定で別のモデルを選んでください。"
      case .deviceNotSupported:
        "このiPhoneでは使えません。設定で別のモデルを選んでください。"
      case .transcriptionNotSupported:
        "このiPhoneでは使えません。"
      case .serviceNotConnected:
        AIAnswerFailure.serviceNotConnected.message
      }
    }
  }

  struct Status: Equatable {
    var limits: [Limit] = []

    var isReady: Bool { limits.isEmpty }

    /// A short phrase for a settings row.
    var summary: String {
      limits.first?.shortLabel ?? "利用できます"
    }

    /// The full sentence for the first reason, for a footer or an alert.
    var message: String? {
      limits.first?.message
    }
  }

  /// The settings keys and engine choices, read in one place so the screens and
  /// the run paths always describe the same configuration.
  static func currentTranscriptionLanguage() -> RecognitionLanguage {
    RecognitionLanguage(
      rawValue: UserDefaults.standard.string(forKey: "memora.transcriptionLanguage") ?? ""
    ) ?? .japanese
  }

  static func hasKey(_ account: String) -> Bool {
    #if DEBUG
    if DebugUIPreview.isRequested("ai-model-fixture") {
      if account.hasPrefix("preview.ready.") { return true }
      if account.hasPrefix("preview.missing.") { return false }
    }
    if DebugUIPreview.isRequested("ai-connected-fixture"), account == LLMProvider.openCode.keychainAccount { return true }
    #endif
    guard let key = KeychainStore.string(forKey: account) else { return false }
    return !key.isEmpty
  }

  /// Whether the on-device transcription engine can run here, including
  /// whether the chosen language is supported.
  static func transcription(language: RecognitionLanguage) async -> Status {
    guard #available(iOS 26.0, *) else {
      return Status(limits: [.needsNewerOS])
    }
    guard SpeechTranscriber.isAvailable else {
      return Status(limits: [.transcriptionNotSupported])
    }
    guard await SpeechTranscriber.supportedLocale(equivalentTo: language.locale) != nil else {
      return Status(limits: [.unsupportedLanguage(language.label)])
    }
    return Status()
  }

  /// Whether the chosen AI engine can answer.
  static func ai(_ engine: AIEngine, provider: LLMProvider, credentialAccount: String? = nil) -> Status {
    switch engine {
    case .automatic:
      if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
        return Status()
      }
      return Status(limits: [.deviceNotSupported])

    case .foundation:
      guard #available(iOS 26.0, *) else { return Status(limits: [.needsNewerOS]) }
      return SystemLanguageModel.default.isAvailable
        ? Status()
        : Status(limits: [.deviceNotSupported])

    case .local:
      return Status(limits: [.notBundled])

    case .cloud:
      return hasKey(credentialAccount ?? provider.keychainAccount)
        ? Status()
        : Status(limits: [.missingKey("AI")])

    case .memora:
      return MemoraIntelligence.isConfigured && hasKey(MemoraIntelligence.tokenAccount)
        ? Status()
        : Status(limits: [.serviceNotConnected])
    }
  }
}
