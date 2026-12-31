import SwiftUI

/// Connect an AI in one step, then choose which one runs. Everything that most
/// people never need sits behind "くわしい設定".
struct AISettingsView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var availability = EngineAvailability.Status()
  @State private var hasWebKey = false
  @State private var providers: [LLMProvider] = []
  @State private var goUsage: OpenCodeGoUsage?
  @State private var showsKeySheet = false
  @State private var showsChatGPTModels = false
  @State private var chatGPTFailure: String?
  @State private var pickingModel: LLMProvider?

  var body: some View {
    MemoraForm {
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
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityIdentifier("settings.ai.effective")

        if let message = availability.message {
          Text(message)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      Section {
        keyRow
        chatGPTRow
      } header: {
        MemoraFormHeader { Text("AIをつなぐ") }
      } footer: {
        if let chatGPTFailure {
          MemoraFormFooter {
            Text(chatGPTFailure)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("settings.ai.chatGPT.failure")
          }
        }
      }

      Section {
        engineOption("自動", subtitle: "内容に合わせて選びます", engine: .automatic)
          .accessibilityIdentifier("settings.ai.engine")
        engineOption("端末内AI", subtitle: "無料。iPhoneの外に送りません", engine: .foundation)
        ForEach(providers) { provider in providerRow(provider) }
        if let plan = connectedChatGPT { chatGPTModelRow(plan) }
        if let bridge = model.registeredLLMs.selectedModel, bridge.isBridge {
          AIServiceRow(title: "Macのモデル", detail: bridge.name, trailing: .check) {
            AIServiceIcon(icon: .desktopcomputer)
          }
        }
      } header: {
        MemoraFormHeader { Text("使うAIを選ぶ") }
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
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          AIAdvancedSettingsView()
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("くわしい設定")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("Macとつなぐ、することごとに選ぶ")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.ai.advanced")
        .memoraEnter()
      }
    }
    .navigationTitle("使うAI")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .memoraScreenEntrance()
    .sheet(isPresented: $showsKeySheet, onDismiss: refresh) { AIKeyConnectSheet() }
    .navigationDestination(item: $pickingModel) { LLMModelPickerView(selectedProvider: $0) }
    .navigationDestination(isPresented: $showsChatGPTModels) { ChatGPTModelPickerView() }
    .onAppear(perform: refresh)
    .task(id: providers.contains(.openCodeGo)) {
      goUsage = providers.contains(.openCodeGo) ? await LLMModelListService.goUsage() : nil
    }
    .onChange(of: model.aiEngine) { _, _ in refresh() }
    .onChange(of: model.aiProvider) { _, _ in refresh() }
    .onChange(of: model.registeredLLMs.revision) { _, _ in refresh() }
  }

  // MARK: - Connecting

  private var keyRow: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      showsKeySheet = true
    } label: {
      AIServiceRow(title: "キーを貼る", detail: "OpenCode、OpenAI、Claudeなど", trailing: .arrow) {
        AIServiceIcon(icon: .key)
      }
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityIdentifier("settings.ai.connect")
    .memoraEnter()
  }

  @ViewBuilder
  private var chatGPTRow: some View {
    if FeatureFlags.isChatGPTSignInEnabled {
      Button {
        if connectedChatGPT != nil {
          showsChatGPTModels = true
        } else {
          chatGPTFailure = nil
          Task { chatGPTFailure = await model.connectChatGPTPlan() }
        }
      } label: {
        AIServiceRow(title: connectedChatGPT != nil ? "ChatGPTとつながっています" : "ChatGPTでログイン",
                     detail: connectedChatGPT != nil ? "モデルを変える、ログアウト" : "契約中のプランで使います",
                     trailing: model.isChatGPTSigningIn ? .working : .arrow) {
          ChatGPTServiceMark()
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
      .disabled(model.isChatGPTSigningIn)
      .accessibilityIdentifier("settings.ai.chatGPT")
      .memoraEnter()
    } else {
      AIServiceRow(title: "ChatGPTでログイン", detail: "契約中のプランで使います", trailing: .pending) {
        ChatGPTServiceMark()
      }
      .accessibilityIdentifier("settings.ai.chatGPT")
    }
  }

  // MARK: - Choosing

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
        }
        Spacer(minLength: MemoraSpacing.sm)
        if selected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .memoraFormRow()
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(selected ? .isSelected : [])
    .memoraEnter()
  }

  /// Tapping the row uses the service; "モデル" at its end changes what runs.
  private func providerRow(_ provider: LLMProvider) -> some View {
    let selected = usedProvider == provider
    return HStack(spacing: MemoraSpacing.sm) {
      Button {
        guard !selected else { return }
        model.useConnectedAI(provider)
        InteractionFeedback.shared.send(.selection)
      } label: {
        AIServiceRow(title: provider.label, detail: detail(of: provider),
                     trailing: selected ? .check : .none) {
          ProviderLogo(provider: provider, size: MemoraIconMetrics.touchTarget)
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityIdentifier("settings.ai.provider.\(provider.rawValue)")
      Button("モデル") { pickingModel = provider }
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .buttonStyle(.plain)
        .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
        .accessibilityLabel("\(provider.label)のモデルを変える")
    }
    .memoraEnter()
  }

  /// The model, and for a monthly plan how much is left of the limit that will
  /// be reached first. Coding with the same plan uses it up too.
  private func detail(of provider: LLMProvider) -> String {
    let name = model.modelName(of: provider)
    guard provider == .openCodeGo, let goUsage else { return name }
    return "\(name)\n\(goUsage.summary)"
  }

  private func chatGPTModelRow(_ plan: RegisteredLLM) -> some View {
    let selected = model.registeredLLMs.selectedID == plan.id
    return Button {
      guard !selected else { return }
      model.registeredLLMs.select(plan.id)
      InteractionFeedback.shared.send(.selection)
    } label: {
      AIServiceRow(title: "ChatGPT", detail: plan.name, trailing: selected ? .check : .none) {
        ChatGPTServiceMark()
      }
    }
    .buttonStyle(MemoraRowButtonStyle())
    .memoraEnter()
  }

  // MARK: - State

  /// The model of a ChatGPT sign-in that can be used right now.
  private var connectedChatGPT: RegisteredLLM? {
    model.isChatGPTPlanReady ? model.registeredLLMs.models.first(where: \.isChatGPTPlan) : nil
  }

  private func refresh() {
    hasWebKey = KeychainStore.has(WebResearchClient.keyName)
    providers = model.connectedAIProviders
    let configuration = model.defaultAIConfiguration
    availability = EngineAvailability.ai(
      configuration.llm.isMemoraIntelligence ? .memora : configuration.engine,
      provider: configuration.llm.provider,
      credentialAccount: configuration.llm.keychainAccount
    )
  }

  private func isEngineSelected(_ engine: AIEngine) -> Bool {
    model.defaultAIConfiguration.engine == engine
  }

  /// The service whose key is used now, if a key is what runs.
  private var usedProvider: LLMProvider? {
    let configuration = model.defaultAIConfiguration
    guard configuration.engine == .cloud, configuration.llm.endpoint == nil,
          configuration.llm.credentialAccount == nil else { return nil }
    return configuration.llm.provider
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
