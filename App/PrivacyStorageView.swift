import SwiftUI

struct PrivacyStorageView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("memora.appLock") private var appLockEnabled = false
  @State private var appLockError: String?
  @State private var consentRevision = 0
  @State private var companyToRevoke: CloudAICompany?

  private var grantedCloudCompanies: [CloudAICompany] {
    _ = consentRevision
    return CloudAIConsentGate.store.grantedCompanies()
  }

  private var cloudAIUsage: [String] {
    var uses: [String] = []
    let summaryUsesCloud = usesCloud(model.summaryConfiguration(for: model.defaultSummaryEngineChoice))
      || usesCloud(model.settingsAIConfiguration)
    if summaryUsesCloud { uses.append("要約") }
    if usesCloud(model.askAIConfiguration) { uses.append("Ask AI") }
    if let source = model.sourceSummaryConfiguration(for: SourceSummaryOptions()), usesCloud(source) {
      uses.append("Web・PDF・動画の要約")
    }
    if BridgeStore.shared.isConnected || model.registeredLLMs.selectedModel?.isBridge == true {
      uses.append("Macとつなぐ")
    }
    return uses
  }

  private var usesCloudAI: Bool { !cloudAIUsage.isEmpty }

  private func usesCloud(_ configuration: (engine: AIEngine, llm: LLMSelection)) -> Bool {
    let engine = AIEngineService.effectiveEngine(configuration.engine)
    return engine == .cloud || engine == .memora
  }

  private var hasWebResearchKey: Bool { KeychainStore.has(WebResearchClient.keyName) }

  private var usesCloudTranscription: Bool {
    EngineAvailability.currentTranscriptionEngine() == .cloud
      && EngineAvailability.hasKey("transcription.\(EngineAvailability.currentTranscriptionProvider().rawValue)")
  }

  private var connectedServiceCount: Int {
    IntegrationCatalog.services.filter { model.integrationHasConnection($0.id) }.count
  }

  var body: some View {
    MemoraForm {
      Section {
        HStack(alignment: .center, spacing: MemoraSpacing.md) {
          Image(icon: .faceid, size: 24)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("Face IDでロック")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("アプリを開く時に確かめます")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }.memoraFormRow()
          Spacer(minLength: MemoraSpacing.sm)
          Toggle("Face IDでロック", isOn: Binding {
            appLockEnabled
          } set: { enabled in
            if enabled, let message = AppLockService.availabilityMessage() {
              appLockError = message
            } else {
              appLockEnabled = enabled
            }
          })
          .labelsHidden()
          .tint(MemoraPalette.action)
          .accessibilityLabel("Face IDでロック")
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()
      } footer: {
        MemoraFormFooter {
        Text("録音中はロックしません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }

      Section {
        HStack(alignment: .center, spacing: MemoraSpacing.md) {
          Image(icon: .iphone, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("このiPhone")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("録音、文字起こし、議事録")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }.memoraFormRow()
          Spacer(minLength: MemoraSpacing.sm)
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isSelected)
        .memoraEnter()

        HStack(alignment: .center, spacing: MemoraSpacing.md) {
          Image(icon: .cloud, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("クラウドに保管")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("機種を変えても続けられます")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }.memoraFormRow()
          Spacer(minLength: MemoraSpacing.sm)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("クラウドに保管、準備中")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("記録の置き場所")
        }
      } footer: {
        MemoraFormFooter {
        Text("機種変更や紛失に備えて、バックアップを書き出してください。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }

      Section {
        outboundRow(icon: .cloud, title: "クラウドAI",
                    detail: usesCloudAI ? cloudAIUsage.joined(separator: "、") : "質問や要約に使う文字だけ",
                    value: usesCloudAI ? "使っています" : "使っていません")

        outboundRow(icon: .waveform, title: "クラウドの文字起こし",
                    detail: "録音した音声",
                    value: usesCloudTranscription ? "使っています" : "使っていません")

        if hasWebResearchKey {
          outboundRow(icon: .gCircle, title: "Web検索",
                      detail: "検索した言葉と、調べた内容",
                      value: "使っています")
        }

        MemoraMenuLink(dividerLeadingInset: 0) {
          IntegrationsView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .plugsConnected, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("連携サービス")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("つないだ先で使う内容")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }.memoraFormRow()
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(connectedServiceCount)件")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("iPhoneの外へ送るもの")
        }
      } footer: {
        MemoraFormFooter {
        Text("自分でメモに書いた場所の名前は、本文として送ることがあります。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }

      Section {
        if grantedCloudCompanies.isEmpty {
          MemoraEmptyNote("まだ同意した会社はありません。クラウドAIを初めて使うときに確認します。")
            .memoraFormRow()
        } else {
          ForEach(grantedCloudCompanies) { company in
            HStack(alignment: .center, spacing: MemoraSpacing.md) {
              Image(icon: .cloud, size: 22)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: MemoraIconMetrics.slot)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(company.displayName)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text("クラウドAIへの送信に同意済み")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }.memoraFormRow()
              Spacer(minLength: MemoraSpacing.sm)
              Button("同意を取り消す", role: .destructive) {
                companyToRevoke = company
              }
              .font(MemoraTypography.secondary)
              .fixedSize(horizontal: true, vertical: false)
              .accessibilityIdentifier("privacy.consent.revoke.\(company.id)")
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .accessibilityElement(children: .contain)
          }
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("クラウドAIへの送信の同意")
        }
      } footer: {
        MemoraFormFooter {
          Text("取り消すと、次にその会社へ送るときに確認します。取り消しただけでは送信しません。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      Section {
        HStack(alignment: .center, spacing: MemoraSpacing.md) {
          Text("声の特徴、場所の情報")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Image(icon: .lockShield, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityElement(children: .combine)
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("はじめから送らないもの")
        }
      } footer: {
        MemoraFormFooter {
        Text("記録ごとに送ってよいかを変える時は、議事録の右上の「…」から。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }
    }
    .navigationTitle("ロックと外部送信")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .alert("アプリロックを設定できません", isPresented: Binding(
      get: { appLockError != nil }, set: { if !$0 { appLockError = nil } }
    )) {
      Button("閉じる", role: .cancel) { appLockError = nil }
    } message: {
      Text(appLockError ?? "")
    }
    .confirmationDialog(
      "同意を取り消しますか？",
      isPresented: Binding(
        get: { companyToRevoke != nil },
        set: { if !$0 { companyToRevoke = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("取り消す", role: .destructive) {
        if let company = companyToRevoke {
          CloudAIConsentGate.store.revoke(company)
          consentRevision += 1
        }
        companyToRevoke = nil
      }
      Button("やめる", role: .cancel) { companyToRevoke = nil }
    } message: {
      Text("\(companyToRevoke?.displayName ?? "")へは、次に同意するまで送信しません。")
    }
  }

  private func outboundRow(icon: MemoraIcon, title: String, detail: String, value: String) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
          .minimumScaleFactor(0.85)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }.memoraFormRow()
      Spacer(minLength: MemoraSpacing.sm)
      Text(value)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .fixedSize(horizontal: true, vertical: false)
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
    .memoraEnter()
  }
}
