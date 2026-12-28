import SwiftUI

/// The cloud AI providers, the saved key and the model used for them.
struct AIServiceModelSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var hasKey = false
  @State private var keySuffix: String?
  @State private var showsKeySheet = false
  @State private var deleteFailed = false
  @State private var customModelName = ""
  @State private var showsCustomModelAlert = false
  @State private var availableModelIDs: [String] = []
  @State private var isLoadingModels = false
  @State private var editingProvider: LLMProvider?
  @State private var hadKeyBeforeSheet = false

  private var provider: LLMProvider { editingProvider ?? model.aiProvider }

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
          LLMProviderPickerView(selectedProvider: provider) { option in
            selectProvider(option)
          }
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("ほかのサービス")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("同じ形式で動くもの")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }.memoraFormRow()
        }
        .memoraEnter()
      }

      Section {
        keyRow
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("\(serviceName(provider))のキー")
        }
      } footer: {
        MemoraFormFooter {
        Text("キーはiPhoneの安全な場所に置きます。料金は、\(provider.company)からキーの持ち主に請求されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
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
            }.memoraFormRow()
            Spacer(minLength: MemoraSpacing.sm)
            if let recommendedModel, model.aiModelID == recommendedModel.id {
              Image(icon: .checkmark, size: 20)
                .foregroundStyle(MemoraPalette.textPrimary)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(!hasKey)
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          LLMModelPickerView(selectedProvider: provider)
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("一覧から選ぶ")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text(availableCountText)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }.memoraFormRow()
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
            }.memoraFormRow()
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(!hasKey)
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("使うモデル")
        }
      }

      Section {
        Button {
          guard MemoraIntelligence.isConfigured else { return }
          model.registeredLLMs.select(nil)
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
            }.memoraFormRow()
            Spacer(minLength: MemoraSpacing.sm)
            if model.aiEngine == .memora {
              Image(icon: .checkmark, size: 20)
                .foregroundStyle(MemoraPalette.textPrimary)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(!MemoraIntelligence.isConfigured)
        .accessibilityAddTraits(model.aiEngine == .memora ? .isSelected : [])

        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("ローカルLLM")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text("通常のAsk AIでは準備中です")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }.memoraFormRow()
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
        MemoraFormHeader {
          SettingsSectionTitle("その他のAI")
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          ModelCapabilitiesView()
        } label: {
          HStack(alignment: .top, spacing: MemoraSpacing.sm) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("長い会議もそのまま読めます")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("選んだモデルに合わせて、参照できる長さを調整します")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }.memoraFormRow()
            Spacer(minLength: MemoraSpacing.sm)
          }
        }
        .accessibilityIdentifier("settings.ai.capabilities")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("モデルの上限")
        }
      }

    }
    .navigationTitle("AIサービスとモデル")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .sheet(isPresented: $showsKeySheet, onDismiss: handleKeySheetDismissal) {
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
      if editingProvider == nil { editingProvider = model.aiProvider }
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
    let configuration = model.defaultAIConfiguration
    let optionHasKey = EngineAvailability.hasKey(option.keychainAccount)
    let active = (configuration.engine == .cloud || configuration.engine == .memora)
      && !configuration.llm.isMemoraIntelligence
      && configuration.llm.provider == option
      && EngineAvailability.hasKey(configuration.llm.keychainAccount)
    return Button {
      selectProvider(option)
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(serviceName(option))
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(optionHasKey ? "キーを保存しています" : "キーを入れると使えます")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }.memoraFormRow()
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
          hadKeyBeforeSheet = hasKey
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
        hadKeyBeforeSheet = hasKey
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

  private func handleKeySheetDismissal() {
    refreshKey()
    Task { await loadAvailableModels() }
    if !hadKeyBeforeSheet, hasKey {
      selectProvider(provider)
    }
    hadKeyBeforeSheet = hasKey
  }

  private func loadAvailableModels() async {
    guard hasKey, !isLoadingModels else { return }
    isLoadingModels = true
    defer { isLoadingModels = false }
    if let ids = try? await LLMModelListService.fetchModels(for: provider) {
      availableModelIDs = ids
    }
  }

  private func selectProvider(_ option: LLMProvider) {
    editingProvider = option
    refreshKey()
    Task { await loadAvailableModels() }
    guard EngineAvailability.hasKey(option.keychainAccount) else { return }
    model.registeredLLMs.select(nil)
    if model.aiProvider != option { model.aiProvider = option }
    model.aiEngine = .cloud
    InteractionFeedback.shared.send(.selection)
  }

  private func selectModel(id: String, name: String) {
    guard !id.isEmpty else { return }
    let target = provider
    guard EngineAvailability.hasKey(target.keychainAccount) else { return }
    if model.aiProvider != target { model.aiProvider = target }
    model.aiModelID = id
    model.aiEngine = .cloud
    model.registeredLLMs.registerAndSelect(provider: target, modelID: id, name: name)
    InteractionFeedback.shared.send(.selection)
  }

  private func useRecommendedModel() {
    guard hasKey, let recommendedModel else { return }
    selectModel(id: recommendedModel.id, name: recommendedModel.name)
  }

  private func useCustomModel() {
    guard hasKey else { return }
    let id = customModelName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty else { return }
    selectModel(id: id, name: id)
  }
}
