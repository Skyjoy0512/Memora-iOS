import SwiftUI

struct NotionSettingsView: View {
  @AppStorage("memora.notionPageID") private var pageID = ""
  @State private var token = ""
  @State private var hasToken = false
  @State private var failure = false
  @State private var showsConnectMoment = false

  private var isConnectedNow: Bool { NotionService.isConfigured }

  var body: some View {
    MemoraForm {
      Section {
        HStack(spacing: 12) {
          SettingsIcon(icon: .key)
          SecureField("インテグレーショントークン", text: $token)
            .textContentType(.password)
        }

        Button("トークンを保存", icon: .checkmark) {
          guard NotionService.storeToken(token) else { failure = true; return }
          token = ""
          hasToken = KeychainStore.has("integration.notion")
        }
        .disabled(token.trimmingCharacters(in: .whitespaces).isEmpty)

        if hasToken {
          Button("トークンを削除", icon: .trash, role: .destructive) {
            guard NotionService.storeToken(nil) else { failure = true; return }
            hasToken = false
          }
        }
      } header: {
        MemoraFormHeader {
          Text("インテグレーション")
        }
      } footer: {
        MemoraFormFooter {
        Text("Notionで作成した接続用のトークンをiPhoneの安全な場所に保存します。")

        }
      }

      Section {
        HStack(spacing: 12) {
          SettingsIcon(icon: .docText)
          // Invalidate synchronously: onChange notifications can coalesce A → B → A.
          TextField("ページID または データベースID", text: Binding(get: { pageID }, set: {
            if $0 != pageID { NotionService.configurationDidChange() }
            pageID = $0
          }))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
      } header: {
        MemoraFormHeader {
          Text("保存先")
        }
      } footer: {
        MemoraFormFooter {
        Text("対象のページをインテグレーションに接続（共有）しておいてください。")

        }
      }

      Section {
        SettingsValue(title: "状態", value: hasToken && !pageID.isEmpty ? "設定済み" : "未設定", icon: .plugsConnected)
      }
    }
    .navigationTitle("Notion")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .serviceConnectMoment(isPresented: $showsConnectMoment, serviceID: "notion", serviceName: "Notion")
    .alert("保存できませんでした", isPresented: $failure) { Button("閉じる", role: .cancel) {} }
    .onAppear {
      hasToken = KeychainStore.has("integration.notion")
    }
    .onChange(of: isConnectedNow) { wasConnected, connected in
      if connected, !wasConnected { showsConnectMoment = true }
    }
  }
}
