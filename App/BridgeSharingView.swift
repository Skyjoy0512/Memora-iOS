import SwiftUI

struct BridgeSharingView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var store = BridgeShareSettingsStore.shared
  @State private var bridge = BridgeStore.shared
  @State private var isSyncing = false
  @State private var isRemoving = false
  @State private var message: String?

  var body: some View {
    @Bindable var store = store
    MemoraForm {
      Section {
        Text("ここで選んだ範囲だけをBridgeへ同期します。初期状態では何も共有しません。")
          .font(.footnote)
          .foregroundStyle(.secondary)
      } header: {
        MemoraFormHeader {
          Text("共有")
        }
      }

      Section {
        Toggle("共有を有効にする", isOn: Binding(
          get: { store.settings.isEnabled },
          set: { enabled in
            store.update { $0.isEnabled = enabled }
            Task {
              if enabled { await sync() } else { await stopSharing() }
            }
          }
        ))
      } footer: {
        MemoraFormFooter {
        Text("音声ファイル、写真、APIキー、会話履歴、位置情報、機密分類の記録は共有しません。共有をオフにすると、Mac側のコピーを外部ツールから参照できなくする削除要求を送ります。")

        }
      }

      if store.settings.isEnabled {
        Section {
          Toggle("議事録の要約", isOn: policyBinding(\.includeSummaries))
          Toggle("文字起こし", isOn: policyBinding(\.includeTranscripts))
          Toggle("ノート", isOn: policyBinding(\.includeNotes))
          Toggle("決定事項と決まっていないこと", isOn: policyBinding(\.includeKnowledge))
          Toggle("タスク", isOn: policyBinding(\.includeTasks))
          Toggle("資料・文書", isOn: policyBinding(\.includeDocuments))
          Toggle("人物情報", isOn: policyBinding(\.includePeople))
        } header: {
          MemoraFormHeader {
            Text("共有するデータ")
          }
        } footer: {
          MemoraFormFooter {
          Text("人物情報とノートは初期状態でオフです。決定事項の根拠は、共有対象の記録に紐づくものだけを含めます。")

          }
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
          MemoraFormFooter {
          Text("フォルダを選ばない場合は、機密分類を除くすべての記録が対象です。フォルダを選ぶと、そのフォルダとサブフォルダの記録に限定されます。")

          }
        }

        Section {
          Button {
            Task { await sync() }
          } label: {
            HStack {
              if isSyncing { MemoraSpinner() }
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
          MemoraFormHeader {
            Text("同期")
          }
        } footer: {
          MemoraFormFooter {
          if !bridge.isConnected { Text("先にMemora Bridgeへ接続してください。") }
          else { Text("同期した内容は、Macの外部ツールから読み取り専用で参照できます。") }

          }
        }
      } else {
        Section {
          LabeledContent("Bridge側のコピー",
                         value: store.settings.pendingRemoval ? "削除待ち" : "共有停止")
          if store.settings.pendingRemoval {
            Text("Bridgeへの削除要求を確認しています。完了するまで、Mac側の既存コピーは参照できる可能性があります。")
              .font(.footnote)
              .foregroundStyle(.secondary)
          }
          Button {
            Task { await stopSharing() }
          } label: {
            HStack {
              if isRemoving { MemoraSpinner() }
              Text(isRemoving ? "削除しています…" : "Bridge側のコピーを削除")
            }
            .frame(maxWidth: .infinity)
          }
          .disabled(isRemoving || !bridge.isConnected)
          if let mirror = bridge.capabilities?.mirror {
            LabeledContent("Bridge上の件数", value: "\(mirror.items)件")
            if let last = mirror.lastSyncedAt {
              LabeledContent("最終同期", value: last)
            }
          }
        } header: {
          MemoraFormHeader {
            Text("Bridge上の共有データ")
          }
        } footer: {
          MemoraFormFooter {
          Text("共有を停止すると、Mac上のコピーは外部ツールから参照できなくなります。SQLiteのWALやバックアップからの物理消去を保証するものではありません。")

          }
        }
      }

      if let message {
        Section { Text(message).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle("外部AIに共有")
    .memoraBackButton(!isSheetRoot)
    .onAppear {
      Task {
        await bridge.refresh()
        await applyPolicy(force: false)
      }
    }
  }

  private func policyBinding(_ keyPath: WritableKeyPath<BridgeShareSettings, Bool>) -> Binding<Bool> {
    Binding(
      get: { store.settings[keyPath: keyPath] },
      set: { value in
        store.update { $0[keyPath: keyPath] = value }
        Task { await applyPolicy(force: false) }
      }
    )
  }

  private func sync() async {
    guard bridge.isConnected else { message = "Memora Bridgeに接続してください。"; return }
    guard !isSyncing else { return }
    isSyncing = true
    defer { isSyncing = false }
    message = nil
    do {
      try await bridge.enforceSharingPolicy(model: model, force: true)
      message = "共有設定をBridgeへ反映しました。"
    } catch {
      message = store.settings.isEnabled
        ? "共有設定をBridgeへ反映できませんでした。次につながった時に、もう一度送ります。\n\(BridgeStore.message(for: error))"
        : BridgeStore.message(for: error)
    }
  }

  private func applyPolicy(force: Bool) async {
    guard bridge.isConnected else { return }
    if store.settings.isEnabled == false && store.settings.pendingRemoval == false { return }
    do {
      try await bridge.enforceSharingPolicy(model: model, force: force)
      if force {
        message = "共有設定をBridgeへ反映しました。"
      } else if store.settings.isEnabled == false && store.settings.pendingRemoval == false {
        message = "共有を停止し、Mac側のコピーを外部ツールから参照できないようにしました。"
      }
    } catch {
      if store.settings.isEnabled {
        message = "共有設定をBridgeへ反映できませんでした。次につながった時に、もう一度送ります。\n\(BridgeStore.message(for: error))"
      } else if store.settings.pendingRemoval {
        message = "共有は停止しましたが、Bridge側の削除を確認できませんでした。次につながった時に、もう一度送ります。\n\(BridgeStore.message(for: error))"
      }
    }
  }

  private func stopSharing() async {
    guard !isRemoving else { return }
    guard bridge.isConnected else {
      message = "共有を停止しました。Bridgeがオフラインのため、接続時に削除します。削除が完了するまで、Mac側の既存コピーは参照できる可能性があります。"
      return
    }
    isRemoving = true
    defer { isRemoving = false }
    do {
      try await bridge.enforceSharingPolicy(model: model)
      message = "共有を停止し、Mac側のコピーを外部ツールから参照できないようにしました。"
    } catch {
      message = "共有は停止しましたが、Bridge側の削除を確認できませんでした。次につながった時に、もう一度送ります。\n\(BridgeStore.message(for: error))"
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
          store.update { $0.folderIDs = [] }
          Task { try? await BridgeStore.shared.enforceSharingPolicy(model: model) }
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
        MemoraFormFooter {
        Text("選んだフォルダの記録だけを共有します。選ばない場合はすべてのフォルダが対象です。")

        }
      }
    }
    .navigationTitle("対象フォルダ")
    .memoraBackButton()
  }

  private func toggle(_ id: UUID) {
    store.update { settings in
      if let index = settings.folderIDs.firstIndex(of: id) {
        settings.folderIDs.remove(at: index)
      } else {
        settings.folderIDs.append(id)
      }
    }
    Task { try? await BridgeStore.shared.enforceSharingPolicy(model: model) }
  }
}
