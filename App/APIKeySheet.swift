import SwiftUI

struct APIKeySheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var provider: String
  var account: String
  /// Set for a language model provider, to show its mark and where to get a key.
  var llmProvider: LLMProvider? = nil
  /// Called after a key is saved or removed, so the caller can refresh.
  var onChange: () -> Void = {}
  @State private var key = ""
  @State private var hasStoredKey = false

  init(provider: String, account: String) {
    self.provider = provider
    self.account = account
  }

  init(llmProvider: LLMProvider, onChange: @escaping () -> Void = {}) {
    self.provider = llmProvider.label
    self.account = llmProvider.keychainAccount
    self.llmProvider = llmProvider
    self.onChange = onChange
  }

  /// Keys are often pasted with a trailing newline or space, which the API
  /// would reject as a wrong key.
  private var trimmedKey: String {
    key.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var consentCompany: CloudAICompany? {
    if let llmProvider { return .llm(llmProvider) }
    if account.hasPrefix("transcription."),
       let provider = CloudProvider(rawValue: String(account.dropFirst("transcription.".count))) {
      return .transcription(provider)
    }
    return nil
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        if let llmProvider {
          Section {
            HStack(spacing: 14) {
              ProviderLogo(provider: llmProvider, size: 44)
              VStack(alignment: .leading, spacing: 2) {
                Text(llmProvider.label)
                  .font(MemoraTypography.rowTitle)
                Text(llmProvider.company)
                  .font(.subheadline)
                  .foregroundStyle(.secondary)
              }.memoraFormRow()
            }
            .padding(.vertical, MemoraSpacing.xs)
          }
        }

        Section {
          SecureField(llmProvider?.keyPlaceholder ?? "キーを入力", text: $key)
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          if hasStoredKey {
            Label("保存済みのキーがあります", icon: .checkmarkSealFill)
              .font(.footnote)
              .foregroundStyle(.secondary)
          }
        } header: {
          MemoraFormHeader {
            Text("\(provider) のAPIキー")
          }
        } footer: {
          MemoraFormFooter {
          Text("iPhoneの安全な場所に保存し、設定画面にも再表示しません。新しいキーを入れると置き換わります。")

          }
        }

        if let llmProvider {
          Section {
            Button("\(llmProvider.company)でキーを作成", icon: .arrowUpRightSquare) {
              openURL(llmProvider.keyConsoleURL)
            }
          } footer: {
            MemoraFormFooter {
            if let note = llmProvider.note {
              Text(note)
            }

            }
          }
        }

        if hasStoredKey {
          Section {
            Button("キーを削除", icon: .trash, role: .destructive) {
              KeychainStore.set(nil, forKey: account)
              hasStoredKey = false
              onChange()
              dismiss()
            }
          }
        }
      }
      .navigationTitle("APIキー")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") {
            saveKey()
          }
          .disabled(trimmedKey.isEmpty)
        }
      }
    }
    .presentationDetents(llmProvider == nil ? [.medium] : [.medium, .large])
    .onAppear {
      hasStoredKey = KeychainStore.has(account)
    }
  }

  private func saveKey() {
    let value = trimmedKey
    guard let company = consentCompany else {
      store(value)
      return
    }
    let entry: CloudAIEntry = account.hasPrefix("transcription.") ? .transcription : .keyRegistration
    let content = entry == .transcription
      ? CloudAIConsentContent.audioTranscription
      : CloudAIConsentContent.languageModel
    Task { @MainActor in
      guard await CloudAIConsentGate.ensureConsent(
        entry: entry, company: company, content: content
      ) else { return }
      store(value)
    }
  }

  @MainActor
  private func store(_ value: String) {
    KeychainStore.set(value, forKey: account)
    hasStoredKey = true
    onChange()
    dismiss()
  }
}
