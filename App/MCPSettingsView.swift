import SwiftUI

/// Prepares the connection that lets an outside assistant — ChatGPT, Claude,
/// and the like — read Memora over MCP. The server itself lives outside this
/// app, so this screen only stores the endpoint, token, and scope.
struct MCPSettingsView: View {
  @State private var token = ""
  @State private var hasToken = false
  @AppStorage(MCPIntegration.serverURLKey) private var serverURL = MCPIntegration.defaultServerURL
  @AppStorage("memora.mcpShareSummaries") private var sharesSummaries = true
  @AppStorage("memora.mcpShareTranscripts") private var sharesTranscripts = false
  @AppStorage("memora.mcpShareJournal") private var sharesJournal = true

  var body: some View {
    MemoraForm {
      Section {
        SettingsValue(title: "状態", value: hasToken ? "設定済み" : "未設定", icon: .plugsConnected)
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("接続")
        }
      } footer: {
        MemoraFormFooter {
        Text("ほかのAIからMemoraの記録を読むには、公開用のサーバーとトークンが必要です。このアプリは接続先と公開範囲を保存します（MCP）。")

        }
      }

      Section {
        HStack(spacing: 12) {
          SettingsIcon(icon: .link)
          TextField("サーバーURL", text: $serverURL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.URL)
        }

        HStack(spacing: 12) {
          SettingsIcon(icon: .key)
          SecureField("アクセストークン", text: $token)
            .textContentType(.password)
        }

        Button("トークンを保存", icon: .checkmark) {
          KeychainStore.set(token, forKey: MCPIntegration.tokenKey)
          token = ""
          hasToken = MCPIntegration.isConfigured
        }
        .disabled(token.trimmingCharacters(in: .whitespaces).isEmpty)

        if hasToken {
          Button("トークンを削除", icon: .trash, role: .destructive) {
            KeychainStore.set(nil, forKey: MCPIntegration.tokenKey)
            hasToken = false
          }
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("サーバー")
        }
      } footer: {
        MemoraFormFooter {
        Text("トークンはiPhoneの安全な場所に保存し、画面には残しません。")

        }
      }

      Section {
        Toggle(isOn: $sharesSummaries) {
          SettingsLabel("会議の要約", icon: .docText)
        }
        Toggle(isOn: $sharesTranscripts) {
          SettingsLabel("文字起こし", icon: .waveform)
        }
        Toggle(isOn: $sharesJournal) {
          SettingsLabel("ジャーナル", icon: .calendar)
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("公開する内容")
        }
      } footer: {
        MemoraFormFooter {
        Text("オフにした内容はほかのAIへの応答に含めません。")

        }
      }

      Section {
        Text("例:「今週の決定事項をまとめて」とChatGPTで聞くと、許可した範囲だけをMemoraから読み取ります。")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Memoraへの接続")
    .memoraBackButton()
    .onAppear {
      hasToken = MCPIntegration.isConfigured
    }
  }
}
