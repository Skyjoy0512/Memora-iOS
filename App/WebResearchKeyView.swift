import SwiftUI

/// Saves or removes the person's own Brave Search API key.
struct WebResearchKeyView: View {
  @State private var key = ""
  @State private var hasKey = KeychainStore.has(WebResearchClient.keyName)
  @State private var failure = false

  var body: some View {
    MemoraForm {
      Section {
        if hasKey {
          Label("キーを保存しています", icon: .checkmarkCircle)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        SecureField("APIキー", text: $key)
          .font(MemoraTypography.body)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
        Button("キーを保存") {
          if KeychainStore.set(key.trimmingCharacters(in: .whitespacesAndNewlines),
                               forKey: WebResearchClient.keyName) {
            key = ""
            hasKey = true
            InteractionFeedback.shared.send(.success)
          } else {
            failure = true
          }
        }
        .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if hasKey {
          Button("キーを削除", role: .destructive) {
            if KeychainStore.set(nil, forKey: WebResearchClient.keyName) {
              hasKey = false
            } else {
              failure = true
            }
          }
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("Brave Search API")
        }
      } footer: {
        MemoraFormFooter {
        Text("「検索して」とチャットで頼むと、質問をBraveへ送って検索します。1回の依頼につき検索1回、AI回答は最大1回。契約に応じて利用料金が発生します。端末の記録・添付は自動で混ぜず、自動で送り直すこともしません。キーはiPhoneの安全な場所へ保存します。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)

        }
      }

      Section {
        Link("Brave Search APIの案内", destination: URL(string: "https://brave.com/search/api/")!)
        Text("「箱根の観光情報を検索して」のように送ってください。入力欄の「Webで検索」をオンにして質問できます。出典と結果は同じチャットに表示し、フォルダに保存できます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .navigationTitle("自分のキーを使う")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .alert("保存できませんでした", isPresented: $failure) {
      Button("閉じる", role: .cancel) {}
    }
    .onAppear { hasKey = KeychainStore.has(WebResearchClient.keyName) }
  }
}
