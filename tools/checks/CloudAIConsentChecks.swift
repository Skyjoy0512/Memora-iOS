import Foundation

@main
struct CloudAIConsentChecks {
  @MainActor
  static func main() async {
    let suite = "CloudAIConsentChecks-\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suite) else { fatalError("defaults") }
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = CloudAIConsentStore(defaults: defaults)

    // Every cloud entry refuses before consent, allows only after consent for
    // that company, and refuses again as soon as it is revoked.
    for entry in CloudAIEntry.allCases {
      let company: CloudAICompany = entry == .transcription ? .openAI : .deepSeek
      precondition(!CloudAIConsentPolicy.allows(entry: entry, company: company, store: store),
                   "\(entry) allowed before consent")
      store.grant(company)
      precondition(CloudAIConsentPolicy.allows(entry: entry, company: company, store: store),
                   "\(entry) refused after consent")
      store.revoke(company)
      precondition(!CloudAIConsentPolicy.allows(entry: entry, company: company, store: store),
                   "\(entry) allowed after revocation")
    }

    // Consent is per company: granting one never opens another.
    store.grant(.openAI)
    precondition(store.isGranted(.openAI))
    precondition(!store.isGranted(.anthropic) && !store.isGranted(.deepSeek))
    precondition(store.grantedCompanies() == [.openAI])
    let reloaded = CloudAIConsentStore(defaults: defaults)
    precondition(reloaded.isGranted(.openAI), "consent did not persist")
    reloaded.revoke(.openAI)
    precondition(!store.isGranted(.openAI))

    // The live gate fails closed with no presenter and stores consent only
    // after the presenter approves.
    CloudAIConsentGate.store = store
    CloudAIConsentGate.presenter = nil
    let ungranted = await CloudAIConsentGate.ensureConsent(
      entry: .summary, company: .anthropic, content: .languageModel)
    precondition(!ungranted, "ungranted send without presenter")
    precondition(!store.isGranted(.anthropic))

    var seen: [CloudAIEntry] = []
    CloudAIConsentGate.presenter = { request in
      seen.append(request.entry)
      return request.entry != .work
    }
    let granted = await CloudAIConsentGate.ensureConsent(
      entry: .summary, company: .anthropic, content: .languageModel)
    precondition(granted)
    precondition(store.isGranted(.anthropic) && seen == [.summary])
    let repeated = await CloudAIConsentGate.ensureConsent(
      entry: .summary, company: .anthropic, content: .languageModel)
    precondition(repeated)
    precondition(seen == [.summary], "consent asked twice after approval")

    let refused = await CloudAIConsentGate.ensureConsent(
      entry: .work, company: .deepSeek, content: .languageModel)
    precondition(!refused, "refusal was not respected")
    precondition(!store.isGranted(.deepSeek) && seen == [.summary, .work])

    // Cancellation/denial is never stored, and remaking consent works later.
    store.revoke(.anthropic)
    CloudAIConsentGate.presenter = { _ in false }
    let denied = await CloudAIConsentGate.ensureConsent(
      entry: .askAI, company: .anthropic, content: .languageModel)
    precondition(!denied)
    precondition(!store.isGranted(.anthropic))

    // Content shown on the sheet is concrete and distinguishes audio uploads
    // from text prompts.
    precondition(CloudAIConsentContent.languageModel.sent.contains("質問や依頼の文"))
    precondition(CloudAIConsentContent.audioTranscription.sent.contains("文字起こしする音声ファイル"))
    precondition(CloudAIConsentContent.audioTranscription.notSent.contains("記録の本文や要約"))

    print("CloudAIConsentChecks: passed (per-entry refusal, per-company persistence, revocation, fail-closed gate, one-time prompt, content boundaries)")
  }
}
