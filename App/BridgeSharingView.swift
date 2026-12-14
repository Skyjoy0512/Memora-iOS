import SwiftUI

struct BridgeSharingView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = BridgeShareSettingsStore.shared
  @State private var bridge = BridgeStore.shared
  @State private var isSyncing = false
  @State private var message: String?

  var body: some View {
    @Bindable var store = store
    MemoraForm {
      Section {
        Text("外部AIに渡す内容を、ここで選んだ範囲だけBridgeへ同期します。初期状態では何も共有しません。")
          .font(.footnote)
          .foregroundStyle(.secondary)
      } header: {
        Text("外部AIへの共有")
      }

      Section {
        Toggle("外部AIへの共有を有効にする", isOn: $store.settings.isEnabled)
      } footer: {
        Text("音声ファイル、写真、APIキー、会話履歴、位置情報、機密分類の記録は共有しません。共有をオフにすると、次回の同期でBridge側のコピーも削除対象になります。")
      }

      if store.settings.isEnabled {
        Section {
          Toggle("議事録の要約", isOn: $store.settings.includeSummaries)
          Toggle("文字起こし", isOn: $store.settings.includeTranscripts)
          Toggle("Knowledge・決定事項", isOn: $store.settings.includeKnowledge)
          Toggle("タスク", isOn: $store.settings.includeTasks)
          Toggle("資料・文書", isOn: $store.settings.includeDocuments)
          Toggle("人物情報", isOn: $store.settings.includePeople)
        } header: {
          Text("共有するデータ")
        } footer: {
          Text("人物情報は初期状態でオフです。Knowledgeの根拠は、共有対象の記録に紐づくものだけを含めます。")
        }

        Section {
          NavigationLink {
            BridgeFolderSelectionView()
          } label: {
            LabeledContent {
              Text(store.settings.folderIDs.isEmpty ? "すべて" : "\(store.settings.folderIDs.count)フォルダ")
                .foregroundStyle(.secondary)
            } label: {
              SettingsLabel("対象フォルダ", icon: .folder)
            }
          }
        } footer: {
          Text("フォルダを選ばない場合は、機密分類を除くすべての記録が対象です。フォルダを選ぶと、そのフォルダとサブフォルダの記録に限定されます。")
        }

        Section {
          Button {
            Task { await sync() }
          } label: {
            HStack {
              if isSyncing { ProgressView().controlSize(.small) }
              Text(isSyncing ? "同期しています…" : "Bridgeへ同期")
            }
            .frame(maxWidth: .infinity)
          }
          .disabled(isSyncing || !bridge.isConnected)
          if let mirror = bridge.capabilities?.mirror {
            LabeledContent("Bridge上の件数", value: "\(mirror.items)件")
            if let last = mirror.lastSyncedAt {
              LabeledContent("最終同期", value: last)
            }
          }
        } header: {
          Text("同期")
        } footer: {
          if !bridge.isConnected { Text("先にMemora Bridgeへ接続してください。") }
          else { Text("同期した内容は、Bridge上のMCP Serverから読み取り専用で参照できます。") }
        }
      }

      if let message {
        Section { Text(message).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle("外部AIに共有")
    .memoraBackButton()
    .onAppear { Task { await bridge.refresh() } }
  }

  private func sync() async {
    guard bridge.isConnected else { message = "Memora Bridgeに接続してください。"; return }
    guard !isSyncing else { return }
    isSyncing = true
    defer { isSyncing = false }
    message = nil
    do {
      if !store.settings.isEnabled {
        let empty: [String: Any] = [
          "items": [], "full": true,
          "syncedAt": ISO8601DateFormatter().string(from: .now)
        ]
        _ = try await bridge.syncMemory(empty)
        message = "共有をオフにしました。Bridge側のミラーも空にしました。"
      } else {
        let snapshot = try BridgeMemorySnapshot.make(model: model, settings: store.settings)
        let result = try await bridge.syncMemory(snapshot)
        message = "\(result.accepted)件を同期しました。"
      }
    } catch {
      message = error.localizedDescription
    }
  }
}

private struct BridgeFolderSelectionView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = BridgeShareSettingsStore.shared

  var body: some View {
    MemoraForm {
      Section {
        Button {
          store.settings.folderIDs = []
        } label: {
          HStack {
            Text("すべてのフォルダ")
            Spacer()
            if store.settings.folderIDs.isEmpty { Image(icon: .checkmark, size: 18) }
          }
        }
      }
      Section {
        ForEach(model.spaces.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { space in
          Button {
            toggle(space.id)
          } label: {
            HStack {
              Text(space.name).foregroundStyle(.primary)
              Spacer()
              if store.settings.folderIDs.contains(space.id) {
                Image(icon: .checkmark, size: 18)
              }
            }
            .frame(minHeight: 44)
          }
        }
      } footer: {
        Text("選んだフォルダの記録だけを共有します。選ばない場合はすべてのフォルダが対象です。")
      }
    }
    .navigationTitle("対象フォルダ")
    .memoraBackButton()
  }

  private func toggle(_ id: UUID) {
    if let index = store.settings.folderIDs.firstIndex(of: id) {
      store.settings.folderIDs.remove(at: index)
    } else {
      store.settings.folderIDs.append(id)
    }
  }
}
