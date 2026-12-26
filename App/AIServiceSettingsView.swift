import SwiftUI

/// The cloud AI providers, the saved key and the model used for them.
struct AIServiceSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var hasKey = false
  @State private var keySuffix: String?
  @State private var showsKeySheet = false
  @State private var deleteFailed = false
  @State private var customModelName = ""
  @State private var showsCustomModelAlert = false
  @State private var availableModelIDs: [String] = []
  @State private var isLoadingModels = false

  private var provider: LLMProvider { model.aiProvider }

  private var displayProviders: [LLMProvider] {
    var list: [LLMProvider] = [provider]
    for candidate in [LLMProvider.openAI, .anthropic, .google] where !list.contains(candidate) {
      list.append(candidate)
    }
    return list
  }

  private var recommendedModel: LLMModelOption? {
    provider.suggestedModels.first
  }

  private var availableCountText: String {
    let count = availableModelIDs.isEmpty ? provider.suggestedModels.count : availableModelIDs.count
    return "このキーで使えるもの \(count)件"
  }

  var body: some View {
    MemoraForm {
      Section {
        ForEach(displayProviders) { option in
          providerRow(option)
        }
        MemoraMenuLink(dividerLeadingInset: 0) {
          LLMProviderPickerView()
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("ほかのサービス")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("同じ形式で動くもの")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()
      }

      Section {
        keyRow
      } header: {
        SettingsSectionTitle("\(serviceName(provider))のキー")
      } footer: {
        Text("キーはiPhoneの安全な場所に置きます。料金は、\(provider.company)からキーの持ち主に請求されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }

      Section {
        Button {
          useRecommendedModel()
        } label: {
          HStack(alignment: .top, spacing: MemoraSpacing.sm) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("おすすめ")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("日本語の要約に合うもの")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            Spacer(minLength: MemoraSpacing.sm)
            if let recommendedModel, model.aiModelID == recommendedModel.id {
              Image(icon: .checkmark, size: 20)
                .foregroundStyle(MemoraPalette.textPrimary)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          LLMModelPickerView()
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("一覧から選ぶ")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text(availableCountText)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()

        Button {
          customModelName = model.aiModelID
          showsCustomModelAlert = true
        } label: {
          MemoraMenuRowContent {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("名前を入れて使う")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("新しく出たモデルなど")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()
      } header: {
        SettingsSectionTitle("使うモデル")
      }

      Section {
        Button {
          model.aiEngine = .memora
          InteractionFeedback.shared.send(.selection)
        } label: {
          HStack(alignment: .top, spacing: MemoraSpacing.sm) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("Memora Intelligence")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("キーなしで使えます（準備中）")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            Spacer(minLength: MemoraSpacing.sm)
            if model.aiEngine == .memora {
              Image(icon: .checkmark, size: 20)
                .foregroundStyle(MemoraPalette.textPrimary)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())

        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("ローカルLLM")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text("通常のAsk AIでは準備中です")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          Spacer(minLength: MemoraSpacing.sm)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)

        MemoraMenuLink(dividerLeadingInset: 0) {
          RegisteredLLMsView()
        } label: {
          Text("登録済みモデルを管理")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      } header: {
        SettingsSectionTitle("その他のAI")
      }
    }
    .navigationTitle("AIサービスとモデル")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .sheet(isPresented: $showsKeySheet, onDismiss: refreshKey) {
      APIKeySheet(llmProvider: provider) { refreshKey() }
    }
    .alert("モデル名を入れる", isPresented: $showsCustomModelAlert) {
      TextField("モデルID", text: $customModelName)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
      Button("使う") { useCustomModel() }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("提供元のドキュメントにあるモデルIDをそのまま入れてください。")
    }
    .alert("キーを削除できませんでした", isPresented: $deleteFailed) {
      Button("閉じる", role: .cancel) {}
    }
    .onAppear {
      refreshKey()
      Task { await loadAvailableModels() }
    }
    .onChange(of: model.aiProvider) { _, _ in
      refreshKey()
      Task { await loadAvailableModels() }
    }
  }

  private func serviceName(_ provider: LLMProvider) -> String {
    switch provider {
    case .anthropic: "Anthropic"
    case .openAI: "OpenAI"
    case .google: "Google"
    default: provider.label
    }
  }

  private func providerRow(_ option: LLMProvider) -> some View {
    let active = option == provider
    let optionHasKey = EngineAvailability.hasKey(option.keychainAccount)
    return Button {
      guard !active else { return }
      model.aiProvider = option
      model.aiEngine = .cloud
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(serviceName(option))
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(optionHasKey ? "キーを保存しています" : "キーを入れると使えます")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        Spacer(minLength: MemoraSpacing.sm)
        if active {
          Text("使用中")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        MemoraDisclosureArrow()
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(active ? .isSelected : [])
    .memoraEnter()
  }

  @ViewBuilder
  private var keyRow: some View {
    if hasKey, let suffix = keySuffix {
      HStack(spacing: MemoraSpacing.md) {
        Button {
          showsKeySheet = true
        } label: {
          Text("••••••••••••\(suffix)")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("保存済みのキーを変更")
        Spacer(minLength: MemoraSpacing.sm)
        Button("削除") {
          if KeychainStore.set(nil, forKey: provider.keychainAccount) {
            refreshKey()
          } else {
            deleteFailed = true
          }
        }
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.danger)
        .frame(minHeight: MemoraSpacing.touchTarget)
      }
    } else {
      Button {
        showsKeySheet = true
      } label: {
        Text("キーを入れる")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  private func refreshKey() {
    hasKey = EngineAvailability.hasKey(provider.keychainAccount)
    if let key = KeychainStore.string(forKey: provider.keychainAccount), !key.isEmpty {
      keySuffix = String(key.suffix(4))
    } else {
      keySuffix = nil
    }
  }

  private func loadAvailableModels() async {
    guard hasKey, !isLoadingModels else { return }
    isLoadingModels = true
    defer { isLoadingModels = false }
    if let ids = try? await LLMModelListService.fetchModels(for: provider) {
      availableModelIDs = ids
    }
  }

  private func useRecommendedModel() {
    guard let recommendedModel else { return }
    model.aiModelID = recommendedModel.id
    model.aiEngine = .cloud
    model.registeredLLMs.register(provider: provider, modelID: recommendedModel.id, name: recommendedModel.name)
    InteractionFeedback.shared.send(.selection)
  }

  private func useCustomModel() {
    let id = customModelName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty else { return }
    model.aiModelID = id
    model.aiEngine = .cloud
    model.registeredLLMs.register(provider: provider, modelID: id, name: id)
    InteractionFeedback.shared.send(.selection)
  }
}
