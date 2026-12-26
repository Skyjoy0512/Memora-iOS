import SwiftUI

struct PrivacyStorageView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("memora.appLock") private var appLockEnabled = false
  @State private var appLockError: String?

  private var usesCloudAI: Bool {
    AIEngineService.effectiveEngine(model.askAIConfiguration.engine) == .cloud
  }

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
          }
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
        Text("録音中はロックしません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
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
          }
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
          }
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
        SettingsSectionTitle("記録の置き場所")
      }

      Section {
        outboundRow(icon: .appleLogo, title: "クラウドAI",
                    detail: "質問や要約に使う文字だけ",
                    value: usesCloudAI ? "使っています" : "使っていません")

        outboundRow(icon: .waveform, title: "クラウドの文字起こし",
                    detail: "録音した音声",
                    value: usesCloudTranscription ? "使っています" : "使っていません")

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
            }
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(connectedServiceCount)件")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()
      } header: {
        SettingsSectionTitle("iPhoneの外へ送るもの")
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
        SettingsSectionTitle("はじめから送らないもの")
      } footer: {
        Text("記録ごとに送ってよいかを変える時は、議事録の右上の「…」から。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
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
      }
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
