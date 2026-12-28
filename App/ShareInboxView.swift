import SwiftUI

struct ShareInboxView: View {
  @Environment(MemoraModel.self) private var model
  @State private var projectID: UUID?
  @State private var deleting: UUID?
  var body: some View {
    MemoraForm {
      if ShareInboxConfiguration.root == nil {
        Section {
          Text("共有拡張はまだ接続されていません。App Groupsと署名の設定が必要です。")
            .foregroundStyle(MemoraPalette.danger)
        }
      } else {
        if model.currentTeamID != nil { Text("共有からの取り込みは個人ワークスペースで利用できます。") }
        if let failure = model.shareInboxFailure { Text(failure).foregroundStyle(MemoraPalette.danger) }
        if model.isImportingShareInbox { MemoraLoadingLabel(label: "取り込んでいます", immediate: true) }
        if model.shareInboxRequests.isEmpty && model.shareInboxRejectedIDs.isEmpty {
          MemoraEmptyState(illustration: .letter, title: "未取り込みの共有はありません")
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        else {
          Picker("取り込み先", selection: $projectID) {
            Text("共有時の保存先").tag(Optional<UUID>.none)
            ForEach(model.spaces) { Text($0.name).tag(Optional($0.id)) }
          }
          ForEach(model.shareInboxRequests) { request in
            Section {
              ForEach(request.items) { item in Text(item.title.isEmpty ? "共有された内容" : item.title).lineLimit(2) }
              Button("もう一度取り込む") { Task { await model.importShareInbox(requestID: request.id, projectID: projectID) } }
              Button("未取り込みの共有を削除", role: .destructive) { deleting = request.id }
            } header: { MemoraFormHeader { Text(request.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ja_JP")))) } }
          }
          .disabled(model.isImportingShareInbox || model.currentTeamID != nil)
        }
        ForEach(model.shareInboxRejectedIDs, id: \.self) { id in
          Section {
            Text("元のアプリから共有し直してください。正常な共有の取り込みは継続します。")
              .foregroundStyle(.secondary)
            Text("\(id.uuidString.prefix(8))…").font(MemoraTypography.metadata).foregroundStyle(.secondary)
              .accessibilityValue(id.uuidString)
            Button("この共有を削除", role: .destructive) { deleting = id }
              .disabled(model.isImportingShareInbox)
          } header: { MemoraFormHeader { Text("読み込めない共有") } }
        }
      }
    }
    .navigationTitle("共有からの取り込み").navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .task { await model.refreshShareInbox() }
    .confirmationDialog("未取り込みの共有を削除しますか？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
      Button("削除", role: .destructive) { if let id = deleting { Task { await model.discardShareRequest(id) } }; deleting = nil }
    } message: { Text("受信キューだけを削除します。取り込み済み資料と元のアプリのデータは残ります。") }
  }
}
