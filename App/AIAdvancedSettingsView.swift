import SwiftUI

/// The parts of "使うAI" that most people never need: the Mac connection, a
/// model per feature, and the full list of services and models.
struct AIAdvancedSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var featureStore = FeatureAIModelStore.shared
  @State private var showsFeatureSettings = false
  @State private var featureRefresh = UUID()

  var body: some View {
    let _ = featureRefresh
    MemoraForm {
      Section {
        MemoraMenuLink {
          BridgeSettingsView()
        } label: {
          AIServiceRow(title: "Macとつなぐ", detail: "MacのAIを、要約と質問に使います") {
            AIServiceIcon(icon: .desktopcomputer)
          }
        }
        .accessibilityValue(BridgeStore.shared.isConnected ? "接続済み" : "未接続")
        .accessibilityIdentifier("settings.ai.bridge")
        .memoraEnter()
      }

      Section {
        featureRow("要約", function: .meetingSummary)
        featureRow("Ask AIの回答", function: .askAI)
        featureRow("Web・PDF・動画の要約", function: .sourceSummary)
      } header: {
        MemoraFormHeader {
          Text("することごとに選ぶ")
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          AIServiceModelSettingsView()
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("AIサービスとモデル")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("キーを変える・消す、モデルの上限")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.ai.services")
        .memoraEnter()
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
        MemoraFormFooter {
        Text(model.registeredLLMs.selectedModel == nil
          ? "登録したモデルを指定すると、標準のAIより優先して使います。"
          : "現在は登録済みモデルを使用中です。標準のAIの変更は、モデルの指定を解除すると反映されます。")
 .fixedSize(horizontal: false, vertical: true)

        }
      }

    }
    .navigationTitle("くわしい設定")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .navigationDestination(isPresented: $showsFeatureSettings) {
      FeatureAIModelSettingsView()
    }
    .onReceive(NotificationCenter.default.publisher(for: .featureAIModelsChanged)) { _ in
      featureRefresh = UUID()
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
}
