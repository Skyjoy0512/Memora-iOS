import SwiftUI

struct AISettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var featureStore = FeatureAIModelStore.shared
  @State private var availability = EngineAvailability.Status()
  @State private var hasWebKey = false
  @State private var showsServices = false
  @State private var showsFeatureSettings = false

  var body: some View {
    MemoraForm {
      Section {
        engineOption("自動", subtitle: "内容に合わせて選びます", engine: .automatic)
          .accessibilityIdentifier("settings.ai.engine")
        engineOption("端末内AI", subtitle: "無料。iPhoneの外に送りません", engine: .foundation)
        serviceRow
        chatGPTRow
      }

      Section {
        featureRow("要約", function: .meetingSummary)
        featureRow("Ask AIの回答", function: .askAI)
        featureRow("スライドと文書", function: .sourceSummary)
      } header: {
        SettingsSectionTitle("することごとに選ぶ")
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
            }
            Spacer(minLength: MemoraSpacing.sm)
          }
        }
        .accessibilityValue(BridgeStore.shared.isConnected ? "接続済み" : "未接続")
        .memoraEnter()
      } header: {
        SettingsSectionTitle("Macにつなぐ")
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
        SettingsSectionTitle("使用中のAI")
      }
    }
    .navigationTitle("使うAI")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .navigationDestination(isPresented: $showsServices) {
      AIServiceSettingsView()
    }
    .navigationDestination(isPresented: $showsFeatureSettings) {
      FeatureAIModelSettingsView()
    }
    .onAppear(perform: refresh)
    .onChange(of: model.aiEngine) { _, _ in refresh() }
    .onChange(of: model.aiProvider) { _, _ in refresh() }
    .onChange(of: model.registeredLLMs.revision) { _, _ in refresh() }
  }

  private func engineOption(_ title: String, subtitle: String, engine: AIEngine) -> some View {
    let selected = model.aiEngine == engine
    return Button {
      guard !selected else { return }
      model.aiEngine = engine
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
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
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(selected ? .isSelected : [])
    .memoraEnter()
  }

  private var serviceRow: some View {
    let selected = model.aiEngine == .cloud || model.aiEngine == .memora
    return Button {
      if model.aiEngine != .cloud, model.aiEngine != .memora {
        model.aiEngine = .cloud
      }
      InteractionFeedback.shared.send(.tap)
      showsServices = true
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("自分のAIサービス")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("キーを入れて使います")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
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

  private var effectiveLabel: String {
    if let registered = model.registeredLLMs.selectedModel { return registered.name }
    let configuration = model.askAIConfiguration
    if AIEngineService.effectiveEngine(configuration.engine) == .cloud {
      return configuration.llm.isMemoraIntelligence ? "Memora Intelligence" : configuration.llm.modelLabel
    }
    return configuration.engine.label
  }
}
