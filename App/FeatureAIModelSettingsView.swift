import SwiftUI

struct FeatureAIModelSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = FeatureAIModelStore.shared

  var body: some View {
    MemoraForm {
      Section {
        ForEach(AIFunction.allCases) { function in
          Picker(selection: Binding(
            get: { store.choice(for: function) },
            set: { store.set($0, for: function) }
          )) {
            Text("標準設定を使う").tag(UUID?.none)
            ForEach(model.registeredLLMs.models) { registered in
              Text(modelLabel(registered))
                .tag(Optional(registered.id))
            }
          } label: {
            VStack(alignment: .leading, spacing: 3) {
              Text(function.title)
              Text(function.detail).font(MemoraTypography.metadata).foregroundStyle(.secondary)
            }
          }
          .pickerStyle(.menu)
        }
      } header: {
        SettingsSectionTitle("機能別AI")
      } footer: {
        Text("指定しない機能は「標準のAI」と登録済みモデルの選択に従います。モデルを削除すると、その機能は標準設定へ戻ります。")
      }

      Section {
        NavigationLink {
          RegisteredLLMsView()
        } label: {
          SettingsLabel("登録済みモデルを管理", icon: .cpu)
        }
      }
    }
    .navigationTitle("機能別AI")
    .memoraBackButton()
    .onReceive(NotificationCenter.default.publisher(for: .featureAIModelsChanged)) { _ in }
  }

  private func modelLabel(_ registered: RegisteredLLM) -> String {
    let ready = EngineAvailability.hasKey(registered.keychainAccount)
    return ready ? registered.name : "\(registered.name)（認証情報未設定）"
  }
}
