import SwiftUI

/// Remote MCP servers whose tools the Ask AI agent may use.
struct MCPServersView: View {
  @Environment(MemoraModel.self) private var model
  @State private var editing: MCPServerConfig?
  @State private var pendingDeletion: MCPServerConfig?

  var body: some View {
    MemoraForm {
      Section {
        if model.mcpServers.isEmpty {
          MemoraEmptyState(illustration: .link, title: "まだ接続先がありません")
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        ForEach(model.mcpServers) { server in
          Button {
            editing = server
          } label: {
            VStack(alignment: .leading, spacing: 3) {
              HStack {
                Text(server.name)
                  .font(.body.weight(.medium))
                  .foregroundStyle(server.isEnabled ? .primary : .secondary)
                Spacer()
                if !server.isEnabled {
                  Text("オフ").font(MemoraTypography.metadata).foregroundStyle(.secondary)
                }
              }
              Text(server.url)
                .font(MemoraTypography.metadata)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }.memoraFormRow()
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .swipeActions {
            Button("削除", icon: .trash, role: .destructive) {
              pendingDeletion = server
            }
          }
        }
        Button("接続先を追加", icon: .plus) {
          editing = MCPServerConfig(id: UUID(), name: "", url: "")
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("Ask AIで使う外部ツール")
        }
      } footer: {
        MemoraFormFooter {
        Text("ほかのサービスの道具を、Ask AIから使えるようにします。MCP（Model Context Protocol）に対応したサーバーをつなぐと、Ask AIがその道具を使えます。例: Notion・Linear・社内システム。確認した無料の読み取りツールのみ自動許可できます。料金が不明な操作・変更・外部への記録送信は実行前に確認します。クラウドのAIを使うときだけ利用できます。")

        }
      }

      Section {
        NavigationLink {
          MCPSettingsView()
        } label: {
          LabeledContent {
            Text(MCPIntegration.isConfigured ? "設定済み" : "未設定")
          } label: {
            SettingsLabel("Memoraへの接続", icon: .plugsConnected)
          }
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("他のAIからMemoraを使う")
        }
      } footer: {
        MemoraFormFooter {
        Text("ChatGPTやClaudeなどに公開する内容を設定します。公開用のMCPサーバーは未接続で、ここでは接続先と公開範囲を保存します。")

        }
      }
    }
    .navigationTitle("MCP")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .sheet(item: $editing) { server in
      MCPServerEditor(server: server)
    }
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
