import SwiftUI

/// Where finished summaries are sent automatically: Zapier, Make, n8n, Slack
/// or any https URL.
struct WebhookSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var editing: WebhookEndpoint?
  @State private var pendingDeletion: WebhookEndpoint?

  var body: some View {
    MemoraForm {
      Section {
        if model.webhookEndpoints.isEmpty {
          MemoraEmptyState(illustration: .link, title: "まだ送り先がありません")
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        ForEach(model.webhookEndpoints) { endpoint in
          Button {
            editing = endpoint
          } label: {
            row(endpoint)
          }
          .buttonStyle(.plain)
          .swipeActions {
            Button("削除", icon: .trash, role: .destructive) {
              pendingDeletion = endpoint
            }
          }
        }
        Button("送り先を追加", icon: .plus) {
          editing = WebhookEndpoint(id: UUID(), name: "", format: .json)
        }
      } footer: {
        MemoraFormFooter {
        Text("要約ができるたびに、タイトル・要約・決まったこと・タスクを選んだ送り先へ自動で送ります。送り先には、URLを呼び出して通知を受け取る仕組み（Webhook）を使います。Zapier・Make・n8nやSlackのIncoming Webhookなどに届けられます。送り先のURLはiPhoneの安全な場所に保存します。")

        }
      }
    }
    .navigationTitle("Webhook")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .sheet(item: $editing) { endpoint in
      WebhookEditor(endpoint: endpoint)
    }
    .confirmationDialog(
      "この送り先を削除しますか？",
      isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
      titleVisibility: .visible
    ) {
      Button("削除", role: .destructive) {
        if let endpoint = pendingDeletion { model.deleteWebhook(endpoint.id) }
        pendingDeletion = nil
      }
      Button("やめる", role: .cancel) { pendingDeletion = nil }
    } message: {
      Text("「\(pendingDeletion?.name ?? "")」と、保存した送り先のURLをこのiPhoneから削除します。")
    }
  }

  private func row(_ endpoint: WebhookEndpoint) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text(endpoint.name.isEmpty ? "名前なし" : endpoint.name)
          .font(.body.weight(.medium))
          .foregroundStyle(endpoint.isEnabled ? .primary : .secondary)
        Spacer()
        if !endpoint.isEnabled {
          Text("オフ").font(MemoraTypography.metadata).foregroundStyle(.secondary)
        }
      }
      Text(endpoint.format.label)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
      if let result = model.webhookResults[endpoint.id] {
        Label(result.message, icon: result.succeeded ? .checkmarkCircleFill : .exclamationmarkTriangle)
          .font(MemoraTypography.metadata)
          .foregroundStyle(result.succeeded ? AnyShapeStyle(.green) : AnyShapeStyle(.orange))
      }
    }.memoraFormRow()
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
  }
}
