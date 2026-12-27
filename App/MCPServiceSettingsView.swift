import SwiftUI

struct MCPServiceSettingsView: View {
  @Environment(MemoraModel.self) private var model
  var preset: MCPServerConfig.Preset
  @State private var editing: MCPServerConfig?
  @State private var pendingDeletion: MCPServerConfig?

  var body: some View {
    let servers = model.mcpServers.filter { $0.validatedPreset == preset }
    MemoraForm {
      Section {
        Text(preset.tokenGuidance)
        Link("公式の接続ガイド", destination: preset.documentationURL)
      } footer: {
        MemoraFormFooter {
        Text("読み取り専用です。接続確認は外部サービスへ通信します。トークンはiPhoneの安全な場所に保存します。")

        }
      }
      Section {
        ForEach(servers) { server in
          Button { editing = server } label: {
            HStack {
              Text(server.name)
              Spacer()
              Text(model.mcpConnectionIsReviewed(server) ? "確認済み" : "要確認")
                .font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
          }
          .contextMenu {
            Button("このiPhoneから接続を削除", icon: .trash, role: .destructive) {
              pendingDeletion = server
            }
          }
        }
        Button(servers.isEmpty ? "トークンを登録" : "別の接続を追加", icon: .plus) { editing = preset.server() }
          .accessibilityIdentifier("connector.preset.add")
      } header: { MemoraFormHeader { SettingsSectionTitle("接続先") } }
    }
    .navigationTitle(preset.name)
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $editing) { MCPServerEditor(server: $0) }
    .confirmationDialog(
      "この接続を削除しますか？",
      isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
      titleVisibility: .visible
    ) {
      Button("削除", role: .destructive) {
        if let server = pendingDeletion { model.deleteMCPServer(server.id) }
        pendingDeletion = nil
      }
      Button("やめる", role: .cancel) { pendingDeletion = nil }
    } message: {
      Text("「\(pendingDeletion?.name ?? "")」と、保存したトークンや認証情報をこのiPhoneから削除します。")
    }
  }
}
