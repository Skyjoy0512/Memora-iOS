import SwiftUI

struct APIKeySheet: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var llmProvider: LLMProvider
  /// Called after a key is saved or removed, so the caller can refresh.
  var onChange: () -> Void = {}
  @State private var key = ""
  @State private var hasStoredKey = false

  init(llmProvider: LLMProvider, onChange: @escaping () -> Void = {}) {
    self.llmProvider = llmProvider
    self.onChange = onChange
  }

  private var provider: String { llmProvider.label }
  private var account: String { llmProvider.keychainAccount }

  /// Keys are often pasted with a trailing newline or space, which the API
  /// would reject as a wrong key.
  private var trimmedKey: String {
    key.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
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

        Section {
          SecureField(llmProvider.keyPlaceholder, text: $key)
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
    .presentationDetents([.medium, .large])
    .onAppear {
      hasStoredKey = KeychainStore.has(account)
    }
  }

  private func saveKey() {
    let value = trimmedKey
    Task { @MainActor in
      guard await CloudAIConsentGate.ensureConsent(
        entry: .keyRegistration, company: .llm(llmProvider), content: .languageModel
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
