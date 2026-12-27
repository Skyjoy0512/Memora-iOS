import SwiftUI

struct RegisteredLLMsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var editing: RegisteredLLM?

  var body: some View {
    MemoraForm {
      Section {
        ForEach(model.registeredLLMs.models) { registered in
          Button { editing = registered } label: {
            HStack(spacing: 12) {
              ProviderLogo(provider: registered.provider, size: 28)
              VStack(alignment: .leading, spacing: 4) {
                Text(registered.name).foregroundStyle(.primary)
                Text("\(registered.provider.label) · \(registered.modelID)")
                  .font(MemoraTypography.metadata).foregroundStyle(.secondary)
              }.memoraFormRow()
              Spacer()
              Image(icon: .pencil).foregroundStyle(.primary)
            }
          }
          .swipeActions {
            Button("登録を削除", icon: .trash, role: .destructive) {
              _ = model.deleteRegisteredLLM(registered.id)
            }
          }
        }
        Button("モデルを追加", icon: .plus) {
          editing = RegisteredLLM(provider: model.aiProvider, modelID: "", name: "")
        }
      } footer: {
        MemoraFormFooter {
        Text("登録したモデルだけがAsk AIの手動選択に表示されます。選択中の登録を削除すると自動に戻ります。APIキーと会話は削除しません。")

        }
      }
      Section {
        Text("自動は「使うAI」の設定に従います。「使うAI」も自動の時は、対応するiPhoneの端末内AIを使います。クラウドを設定した時は、そのAIサービスとモデルを使います。")
          .font(.footnote).foregroundStyle(.secondary)
      } header: { MemoraFormHeader { SettingsSectionTitle("自動") } }
    }
    .navigationTitle("登録済みモデル")
    .memoraBackButton()
    .sheet(item: $editing) { RegisteredLLMEditor(draft: $0) }
  }
}
