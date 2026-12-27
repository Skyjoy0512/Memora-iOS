import SwiftUI

struct RegisteredLLMEditor: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var cancelsEditing = false
  @State private var editorCompleted = false
  @State var draft: RegisteredLLM
  @State private var showsKey = false
  @State private var saveError = false
  @State private var hasKey = false

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          Picker(selection: $draft.provider) {
            ForEach(LLMProvider.allCases) { provider in
              Label(provider.label, image: provider.logoAssetName).tag(provider)
            }
          } label: {
            SettingsLabel("AIサービス", icon: .cloud)
          }
          LabeledContent {
            TextField("例: 仕事用モデル", text: $draft.name)
              .multilineTextAlignment(.trailing)
          } label: {
            SettingsLabel("表示名", icon: .pencil)
          }
          LabeledContent {
            TextField("モデルID", text: $draft.modelID)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .multilineTextAlignment(.trailing)
          } label: {
            SettingsLabel("モデルID", icon: .cpu)
          }
          Menu {
            ForEach(draft.provider.suggestedModels) { option in
              Button(option.name) {
                draft.modelID = option.id
                if draft.name.isEmpty { draft.name = option.name }
              }
            }
          } label: {
            SettingsLabel("候補から入力", icon: .listBulletRectangle)
          }
          Toggle("ツール呼び出しに対応", isOn: Binding(get: { draft.supportsToolCalling ?? true }, set: { draft.supportsToolCalling = $0 }))
        } footer: {
          MemoraFormFooter {
          Text("APIにはモデルIDを送ります。Function Calling対応モデルだけツール呼び出しをオンにしてください。オフでは外部ツールや書き込み操作を実行しません。")

          }
        }
        Section {
          Button { showsKey = true } label: {
            SettingsLabel(hasKey ? "APIキーを変更" : "APIキーを設定", icon: .key)
          }
        } footer: {
          MemoraFormFooter {
          Text("キーはAIサービスごとにiPhoneの安全な場所へ保存します。手動でこのモデルを選ぶと、質問と対象の記録をこのAIサービスへ送ります。")

          }
        }
      }
      .navigationTitle("モデルを登録")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { cancelsEditing = true }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") {
            if model.registeredLLMs.save(draft) { editorCompleted = true; dismiss() } else { saveError = true }
          }
          .disabled(draft.modelID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      .sheet(isPresented: $showsKey) {
        APIKeySheet(llmProvider: draft.provider) { refreshKey() }
      }
      .onAppear(perform: refreshKey)
      .onChange(of: draft.provider) { _, _ in refreshKey() }
      .alert("保存できませんでした", isPresented: $saveError) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("同じAIサービスとモデルIDはすでに登録されています。既存のモデルを編集してください。")
      }
    }
    .protectsEditorDraft(key: "editor.\(model.currentTeamID ?? "personal").llm.\(model.registeredLLMs.models.contains { $0.id == draft.id } ? draft.id.uuidString : "new")",
      fields: [
        EditorDraftField("provider", $draft.provider),
        EditorDraftField("name", $draft.name),
        EditorDraftField("model", $draft.modelID),
        EditorDraftField("tools", $draft.supportsToolCalling)
      ], cancels: $cancelsEditing, completed: editorCompleted)
  }

  private func refreshKey() {
    hasKey = EngineAvailability.hasKey(draft.provider.keychainAccount)
  }
}
