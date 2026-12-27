import SwiftUI

struct AISettingsView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var featureStore = FeatureAIModelStore.shared
  @State private var availability = EngineAvailability.Status()
  @State private var hasWebKey = false
  @State private var showsServices = false
  @State private var showsFeatureSettings = false
  @State private var featureRefresh = UUID()

  var body: some View {
    let _ = featureRefresh
    MemoraForm {
      Section {
        engineOption("自動", subtitle: "内容に合わせて選びます", engine: .automatic)
          .accessibilityIdentifier("settings.ai.engine")
        engineOption("端末内AI", subtitle: "無料。iPhoneの外に送りません", engine: .foundation)
        serviceRow
        chatGPTRow
      }

      Section {
        let modelOptions = [MemoraMenuPickerOption<UUID?>(value: nil, title: "指定なし・標準のAIを使う")]
          + model.registeredLLMs.models.map { registered in
            let ready = EngineAvailability.hasKey(registered.keychainAccount)
            return MemoraMenuPickerOption<UUID?>(
              value: registered.id,
              title: ready ? registered.name : "\(registered.name)（まだ使えません）",
              isEnabled: ready)
          }
        MemoraMenuPicker(
          title: "登録したモデルを指定",
          selection: Binding(
            get: { model.registeredLLMs.selectedID },
            set: { model.registeredLLMs.select($0) }
          ),
          options: modelOptions,
          identifier: "settings.ai.registeredModel")
      } footer: {
        Text(model.registeredLLMs.selectedModel == nil
          ? "登録したモデルを指定すると、標準のAIより優先して使います。"
          : "現在は登録済みモデルを使用中です。標準のAIの変更は、モデルの指定を解除すると反映されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      Section {
        featureRow("要約", function: .meetingSummary)
        featureRow("Ask AIの回答", function: .askAI)
        featureRow("Web・PDF・動画の要約", function: .sourceSummary)
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("することごとに選ぶ")
        }
      }

      Section {
        MemoraMenuLink {
          BridgeSettingsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .desktopcomputer, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 44, height: 44)
              .background(MemoraPalette.selection,
                          in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("Macとつなぐ")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("MacのAIを、要約と質問に使います")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
            Spacer(minLength: MemoraSpacing.sm)
          }
        }
        .accessibilityValue(BridgeStore.shared.isConnected ? "接続済み" : "未接続")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("Macにつなぐ")
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          WebResearchSettingsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .gCircle, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("Web検索")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(hasWebKey ? "入" : "未設定")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.ai.webSearch")
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          ModelCapabilitiesView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .sliderHorizontal3, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("モデルの上限")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
          }
        }
        .memoraEnter()
      }

      Section {
        LabeledContent {
          Text(effectiveLabel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.trailing)
        } label: {
          Text("いま使うAI")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .accessibilityIdentifier("settings.ai.effective")

        LabeledContent {
          Text(availability.summary)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.trailing)
        } label: {
          Text("状態")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }

        if let message = availability.message {
          Text(message)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("使用中のAI")
        }
      }
    }
    .navigationTitle("使うAI")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .memoraScreenEntrance()
    .navigationDestination(isPresented: $showsServices) {
      AIServiceModelSettingsView()
    }
    .navigationDestination(isPresented: $showsFeatureSettings) {
      FeatureAIModelSettingsView()
    }
    .onAppear(perform: refresh)
    .onChange(of: model.aiEngine) { _, _ in refresh() }
    .onChange(of: model.aiProvider) { _, _ in refresh() }
    .onChange(of: model.registeredLLMs.revision) { _, _ in refresh() }
    .onReceive(NotificationCenter.default.publisher(for: .featureAIModelsChanged)) { _ in
      featureRefresh = UUID()
    }
  }

  private func engineOption(_ title: String, subtitle: String, engine: AIEngine) -> some View {
    let selected = isEngineSelected(engine)
    return Button {
      guard !selected else { return }
      if engine == .automatic || engine == .foundation {
        model.registeredLLMs.select(nil)
      }
      model.aiEngine = engine
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(subtitle)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
        Spacer(minLength: MemoraSpacing.sm)
        if selected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(selected ? .isSelected : [])
    .memoraEnter()
  }

  private var serviceRow: some View {
    let selected = usesCloudService
    return Button {
      InteractionFeedback.shared.send(.tap)
      showsServices = true
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("自分のAIサービス")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("キーを入れて使います")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
        Spacer(minLength: MemoraSpacing.sm)
        if selected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        MemoraDisclosureArrow()
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("settings.ai.services")
    .memoraEnter()
  }

  @ViewBuilder
  private var chatGPTRow: some View {
    if FeatureFlags.isChatGPTSignInEnabled {
      Button {
        Task { await model.signInWithChatGPT() }
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text("ChatGPTでサインイン")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraDisclosureArrow()
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
    } else {
      HStack(spacing: MemoraSpacing.sm) {
        Text("ChatGPTでサインイン")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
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
      .accessibilityLabel("ChatGPTでサインイン、準備中")
    }
  }

  private func featureRow(_ title: String, function: AIFunction) -> some View {
    let value = featureStore.model(for: function, in: model.registeredLLMs.models)?.name ?? "自動"
    return Button {
      showsFeatureSettings = true
    } label: {
      MemoraMenuRowContent {
        HStack(spacing: MemoraSpacing.sm) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text(value)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityIdentifier("settings.ai.feature.\(function.rawValue)")
    .memoraEnter()
  }

  private func refresh() {
    hasWebKey = KeychainStore.has(WebResearchClient.keyName)
    let configuration = model.askAIConfiguration
    availability = EngineAvailability.ai(
      configuration.llm.isMemoraIntelligence ? .memora : configuration.engine,
      provider: configuration.llm.provider,
      credentialAccount: configuration.llm.keychainAccount
    )
  }

  private var currentAIConfiguration: (engine: AIEngine, llm: LLMSelection) {
    model.defaultAIConfiguration
  }

  private func isEngineSelected(_ engine: AIEngine) -> Bool {
    let configuration = currentAIConfiguration
    switch engine {
    case .automatic: return configuration.engine == .automatic
    case .foundation: return configuration.engine == .foundation
    default: return false
    }
  }

  private var usesCloudService: Bool {
    let configuration = currentAIConfiguration
    return (configuration.engine == .cloud || configuration.engine == .memora)
      && !configuration.llm.isMemoraIntelligence
  }

  private var effectiveLabel: String {
    if let registered = model.registeredLLMs.selectedModel { return registered.name }
    let configuration = model.defaultAIConfiguration
    if AIEngineService.effectiveEngine(configuration.engine) == .cloud {
      return configuration.llm.isMemoraIntelligence ? "Memora Intelligence" : configuration.llm.modelLabel
    }
    return configuration.engine.label
  }
}
