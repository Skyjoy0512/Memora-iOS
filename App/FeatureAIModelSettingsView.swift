import SwiftUI

struct FeatureAIModelSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = FeatureAIModelStore.shared

  var body: some View {
    MemoraForm {
      Section {
        ForEach(AIFunction.allCases) { function in
          let options = [
            MemoraMenuPickerOption<UUID?>(value: nil, title: "標準設定を使う")
          ] + model.registeredLLMs.models.map { registered in
            MemoraMenuPickerOption<UUID?>(value: registered.id, title: modelLabel(registered))
          }
          MemoraMenuPicker(
            title: function.title,
            subtitle: function.detail,
            selection: Binding(
              get: { store.choice(for: function) },
              set: { store.set($0, for: function) }
            ),
            options: options,
            identifier: "settings.featureAI.\(function.rawValue)")
        }
      } header: {
        MemoraFormHeader {
          Text("することごとに選ぶ")
        }
      } footer: {
        MemoraFormFooter {
        Text("指定しない機能は「標準のAI」と登録済みモデルの選択に従います。モデルを削除すると、その機能は標準設定へ戻ります。")

        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          RegisteredLLMsView()
        } label: {
          SettingsLabel("登録済みモデルを管理", icon: .cpu)
        }
      }
    }
    .navigationTitle("することごとに選ぶ")
    .memoraBackButton()
    .onReceive(NotificationCenter.default.publisher(for: .featureAIModelsChanged)) { _ in }
  }

  private func modelLabel(_ registered: RegisteredLLM) -> String {
    let ready = EngineAvailability.hasKey(registered.keychainAccount)
    return ready ? registered.name : "\(registered.name)（まだ使えません）"
  }
}
