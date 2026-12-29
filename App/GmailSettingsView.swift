import SwiftUI

/// Connects Gmail read-only, so the Ask AI agent can search and read mail.
struct GmailSettingsView: View {
  @State private var gmail = GmailService.shared
  @State private var errorMessage: String?
  @State private var isConfirmingDisconnect = false
  @State private var showsConnectMoment = false

  var body: some View {
    MemoraForm {
      Section {
        if gmail.isConnected {
          LabeledContent("連携中のアカウント", value: gmail.connectedEmail ?? "Gmail")
          MemoraMenuLink(dividerLeadingInset: 0) {
            GlossaryView()
          } label: {
            SettingsLabel("メールから用語集を作る", icon: .characterBookClosed)
          }
          Button("連携を解除", role: .destructive) {
            isConfirmingDisconnect = true
          }
        } else {
          Button {
            connect()
          } label: {
            HStack {
              AIPluginIconView(icon: .resolve(pluginID: "service:gmail", name: "Gmail"))
              Text("Gmailと連携")
              Spacer()
              if gmail.isWorking { MemoraSpinner() }
            }
          }
          .disabled(!GmailService.isConfigured || gmail.isWorking)
        }
      } footer: {
        MemoraFormFooter {
        Text("読み取り専用で連携します。Ask AIのエージェントがメールを検索して読めるようになります。送信・削除・変更はしません。読んだメールは、質問に答えるため選んでいるAIへ送られます。")

        }
      }

      if !GmailService.isConfigured {
        Section {
          Label("このバージョンにはGoogleの接続設定がまだ入っていません。設定されるまで連携できません。", icon: .exclamationmarkTriangle)
            .foregroundStyle(.secondary)
        }
      }

      if let errorMessage {
        Section {
          Label(errorMessage, icon: .exclamationmarkTriangle)
            .foregroundStyle(.secondary)
        }
      }
    }
    .navigationTitle("Gmail")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .serviceConnectMoment(isPresented: $showsConnectMoment, serviceID: "gmail", serviceName: "Gmail")
    .confirmationDialog("Gmailとの連携を解除しますか？", isPresented: $isConfirmingDisconnect, titleVisibility: .visible) {
      Button("連携を解除", role: .destructive) {
        Task { await gmail.disconnect() }
      }
      Button("やめる", role: .cancel) {}
    }
  }

  private func connect() {
    errorMessage = nil
    Task {
      do {
        try await gmail.connect()
        showsConnectMoment = true
      } catch GmailError.cancelled {
        // Closing Google's sheet is not an error worth showing.
      } catch {
        errorMessage = error.memoraUserMessage
      }
    }
  }
}
