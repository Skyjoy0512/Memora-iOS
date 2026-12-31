import Foundation

/// One action that sends content to a third-party AI company. Each entry is
/// kept distinct so refusal tests can cover every screen or background job.
enum CloudAIEntry: String, CaseIterable, Sendable {
  case keyRegistration
  case summary
  case askAI
  case work
  case diagrams
  case slides
  case knowledge
  case research
  case edit
  case transcription

  var label: String {
    switch self {
    case .keyRegistration: "キーの登録"
    case .summary: "要約"
    case .askAI: "Ask AI"
    case .work: "ワーク"
    case .diagrams: "図解"
    case .slides: "スライド"
    case .knowledge: "知識の抽出"
    case .research: "調べもの"
    case .edit: "文章の修正"
    case .transcription: "クラウド文字起こし"
    }
  }
}

/// A company that can receive content from the app. Consent is stored per
/// company, so the same company (for example OpenAI for answers and audio)
/// has one revocable permission.
enum CloudAICompany: String, CaseIterable, Identifiable, Sendable {
  case openAI
  case anthropic
  case google
  case deepSeek
  case moonshot
  case xAI
  case mistral
  case qwen
  case openRouter
  case openCode
  case deepgram
  case memora

  var id: String { rawValue }

  var displayName: String {
    switch self {
    case .openAI: "OpenAI"
    case .anthropic: "Anthropic"
    case .google: "Google"
    case .deepSeek: "DeepSeek"
    case .moonshot: "Moonshot AI"
    case .xAI: "xAI"
    case .mistral: "Mistral AI"
    case .qwen: "Alibaba Cloud Model Studio"
    case .openRouter: "OpenRouter"
    case .openCode: "OpenCode"
    case .deepgram: "Deepgram"
    case .memora: "Memora"
    }
  }

}

/// What is and is not sent for one consent request. The sheet shows these
/// lists verbatim, so people decide with the real boundary in view.
struct CloudAIConsentContent: Equatable, Sendable {
  var sent: [String]
  var notSent: [String]

  static let languageModel = CloudAIConsentContent(
    sent: ["質問や依頼の文", "選んだ記録の本文・要約", "添付した資料や写真から読み取った文字",
           "自分のメモ（外のAIにも読ませる設定にした時だけ）"],
    notSent: ["選んでいない記録", "音声ファイルそのもの", "パスワードやAPIキー"]
  )

  static let audioTranscription = CloudAIConsentContent(
    sent: ["文字起こしする音声ファイル", "言語の設定と用語集（登録している場合）"],
    notSent: ["選んでいない音声", "記録の本文や要約", "パスワードやAPIキー"]
  )

  static func forEntry(_ entry: CloudAIEntry) -> Self {
    entry == .transcription ? .audioTranscription : .languageModel
  }
}

struct CloudAIConsentRequest: Identifiable, Sendable {
  var id = UUID()
  var entry: CloudAIEntry
  var company: CloudAICompany
  var content: CloudAIConsentContent
}

/// Persisted per-company consent. A timestamp keeps the setting inspectable
/// without storing any content or credentials.
final class CloudAIConsentStore {
  static let storageKey = "memora.cloudAIConsent.v1"
  private let defaults: UserDefaults
  private let key: String

  init(defaults: UserDefaults = .standard, key: String = CloudAIConsentStore.storageKey) {
    self.defaults = defaults
    self.key = key
  }

  func isGranted(_ company: CloudAICompany) -> Bool {
    records()[company.id] != nil
  }

  func isGranted(companyID: String) -> Bool {
    records()[companyID] != nil
  }

  @discardableResult
  func grant(_ company: CloudAICompany, at date: Date = .now) -> Bool {
    var next = records()
    next[company.id] = date.timeIntervalSince1970
    defaults.set(next, forKey: key)
    return true
  }

  func revoke(_ company: CloudAICompany) {
    var next = records()
    next.removeValue(forKey: company.id)
    defaults.set(next, forKey: key)
  }

  func revokeAll() {
    defaults.removeObject(forKey: key)
  }

  func grantedCompanies() -> [CloudAICompany] {
    let stored = records()
    return CloudAICompany.allCases.filter { stored[$0.id] != nil }
  }

  private func records() -> [String: Double] {
    defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
  }
}

/// Pure allowance policy shared by the app and host checks.
enum CloudAIConsentPolicy {
  static func allows(entry: CloudAIEntry, company: CloudAICompany, store: CloudAIConsentStore) -> Bool {
    _ = entry
    return store.isGranted(company)
  }
}

/// Central gate called by every cloud entry before any request leaves the
/// device. On-device engines never call this gate. With no presenter attached
/// (for example an extension or a background run), an ungranted company fails
/// closed and nothing is sent.
@MainActor
enum CloudAIConsentGate {
  static var store = CloudAIConsentStore()
  static var presenter: (@MainActor (CloudAIConsentRequest) async -> Bool)?

  static func isGranted(company: CloudAICompany) -> Bool {
    CloudAIConsentPolicy.allows(entry: .askAI, company: company, store: store)
  }

  static func ensureConsent(
    entry: CloudAIEntry,
    company: CloudAICompany,
    content: CloudAIConsentContent,
    forcePrompt: Bool = false
  ) async -> Bool {
    if !forcePrompt, isGranted(company: company) { return true }
    guard let presenter else { return false }
    let request = CloudAIConsentRequest(entry: entry, company: company, content: content)
    guard await presenter(request) else { return false }
    store.grant(company)
    return true
  }

}
