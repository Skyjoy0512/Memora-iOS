import SwiftUI
import UIKit

struct BridgeSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = BridgeStore.shared
  @State private var share = BridgeShareSettingsStore.shared
  @State private var baseURL = ""
  @State private var code = ""
  @State private var fingerprint = ""
  @State private var deviceName = UIDevice.current.name
  @State private var isScannerPresented = false
  @State private var isDisconnectPresented = false
  @State private var isTesting = false
  @State private var message: String?

  var body: some View {
    MemoraForm {
      if let connection = store.connection {
        connected(connection)
      } else {
        pairing
      }
      if let message {
        Section { Text(message).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle("Memora Bridge")
    .memoraBackButton()
    .onAppear {
      if let connection = store.connection {
        baseURL = connection.baseURL
        fingerprint = connection.fingerprint
      }
      #if DEBUG
      if ProcessInfo.processInfo.environment["MEMORA_BRIDGE_RESET"] == "1" {
        store.disconnect()
      }
      if store.connection == nil {
        let environment = ProcessInfo.processInfo.environment
        if let value = environment["MEMORA_BRIDGE_URL"] { baseURL = value }
        if let value = environment["MEMORA_BRIDGE_CODE"] { code = value }
        if let value = environment["MEMORA_BRIDGE_FINGERPRINT"] { fingerprint = value }
      }
      #endif
      Task { await store.refresh() }
    }
    .onChange(of: store.lastError) { _, value in
      if let value { message = value }
    }
    .sheet(isPresented: $isScannerPresented) {
      NavigationStack {
        BridgeQRScannerView { scanned in
          baseURL = scanned.url
          code = scanned.code
          fingerprint = scanned.fingerprint ?? ""
          isScannerPresented = false
        }
        .ignoresSafeArea()
        .navigationTitle("QRコード")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) { isScannerPresented = false }
          }
        }
      }
    }
    .confirmationDialog("Bridgeとの接続を解除しますか？", isPresented: $isDisconnectPresented, titleVisibility: .visible) {
      Button("接続を解除", role: .destructive) {
        store.disconnect()
        model.registeredLLMs.removeBridgeModels()
        message = "Bridgeとの接続を解除しました。登録済みのBridgeモデルも削除しました。"
      }
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("iPhoneの記録は削除されません。Mac側でBridgeを停止する場合は、Bridgeのプロセスも終了してください。")
    }
  }

  private var pairing: some View {
    Group {
      Section {
        Button {
          isScannerPresented = true
        } label: {
          Label("QRコードを読み取る", icon: .camera)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle())
        .listRowInsets(EdgeInsets(top: MemoraSpacing.sm, leading: MemoraSpacing.screen,
                                  bottom: MemoraSpacing.sm, trailing: MemoraSpacing.screen))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .disabled(store.isWorking)
      } header: {
        Text("Bridgeに接続")
      } footer: {
        Text("MacのMemora Bridgeに表示されるQRコードを使います。コードは短時間だけ有効です。接続後は証明書を固定し、HTTPでは接続しません。")
      }

      Section {
        DisclosureGroup("手動で接続") {
          LabeledContent("URL") {
            TextField("https://192.168.1.10:8765", text: $baseURL)
              .keyboardType(.URL)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("8桁のコード") {
            TextField("12345678", text: $code)
              .keyboardType(.numberPad)
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("証明書 SHA-256") {
            TextField("AB12…", text: $fingerprint)
              .textInputAutocapitalization(.characters)
              .autocorrectionDisabled()
              .multilineTextAlignment(.trailing)
          }
          LabeledContent("このiPhoneの名前") {
            TextField("Memora", text: $deviceName)
              .multilineTextAlignment(.trailing)
          }
          Button {
            Task { await connect() }
          } label: {
            HStack {
              if store.isWorking { ProgressView().controlSize(.small) }
              Text(store.isWorking ? "接続しています…" : "接続")
            }
            .frame(maxWidth: .infinity)
          }
          .disabled(store.isWorking || baseURL.isEmpty || code.isEmpty)
        }
      }
    }
  }

  private func connected(_ connection: BridgeConnection) -> some View {
    Group {
      Section {
        LabeledContent("接続先", value: connection.name)
        LabeledContent("状態", value: connectionStateLabel)
        LabeledContent("最終接続", value: connection.lastConnectedAt.formatted(date: .abbreviated, time: .shortened))
        if let mirror = store.capabilities?.mirror {
          LabeledContent("共有データ", value: "\(mirror.items)件")
          if let last = mirror.lastSyncedAt {
            LabeledContent("最終同期", value: last)
          }
        }
        DisclosureGroup("接続情報") {
          LabeledContent("URL", value: connection.baseURL)
          LabeledContent("Bridge", value: store.capabilities?.version ?? connection.bridgeVersion ?? "不明")
        }
      } footer: {
        Text("証明書は接続時に固定されています。URLが変わった場合は接続を解除して再ペアリングしてください。")
      }

      if store.capabilities == nil, let error = store.lastError {
        Section {
          Text(error)
            .font(.footnote)
            .foregroundStyle(.secondary)
        } footer: {
          Text("記録はこのiPhoneに残っています。")
        }
      }

      Section {
        NavigationLink { BridgeAgentListView() } label: {
          LabeledContent {
            Text(modelSummary).foregroundStyle(.secondary)
          } label: {
            SettingsLabel("エージェントとモデル", icon: .cpu)
          }
        }
        NavigationLink { BridgeSharingView() } label: {
          LabeledContent {
            Text(share.settings.isEnabled ? "オン" : "オフ")
              .foregroundStyle(.secondary)
          } label: {
            SettingsLabel("共有するデータ", icon: .externaldrive)
          }
        }
        Button {
          Task { await testConnection() }
        } label: {
          HStack {
            if isTesting { ProgressView().controlSize(.small) }
            SettingsLabel(isTesting ? "接続を確認しています…" : "接続テスト", icon: .checkmarkSeal)
          }
        }
        .disabled(store.isWorking || isTesting)
        Button { Task { await store.refresh() } } label: {
          SettingsLabel("更新", icon: .arrowClockwise)
        }
        .disabled(store.isWorking)
      } header: {
        Text("外部AI")
      } footer: {
        Text("登録したモデルは「AIモデル」の登録済みモデル、Ask AI、要約のモデル選択に表示されます。Bridgeが停止していると実行できません。")
      }

      Section {
        Button(role: .destructive) {
          isDisconnectPresented = true
        } label: {
          SettingsLabel("Bridgeとの接続を解除", icon: .minusCircle)
        }
      }
    }
  }

  private var connectionStateLabel: String {
    if store.capabilities != nil { return "接続済み" }
    if store.isWorking { return "確認中…" }
    return store.lastError == nil ? "未確認" : "応答なし"
  }

  private var registeredBridgeCount: Int {
    model.registeredLLMs.models.filter(\.isBridge).count
  }

  private var modelSummary: String {
    if let agents = store.capabilities?.agents {
      let count = agents.filter(\.available).reduce(0) { $0 + $1.models.count }
      if count > 0 { return "\(count)件" }
    }
    return registeredBridgeCount > 0 ? "\(registeredBridgeCount)件登録済み" : "なし"
  }

  private func testConnection() async {
    guard !isTesting else { return }
    isTesting = true
    defer { isTesting = false }
    do {
      let result = try await store.testConnection()
      message = "接続テストに成功しました（\(result)）。"
    } catch {
      message = "接続テストに失敗しました：\(BridgeStore.message(for: error))"
    }
  }

  private func connect() async {
    message = nil
    do {
      try await store.connect(baseURL: baseURL, fingerprint: fingerprint, code: code, deviceName: deviceName)
      if let endpoint = store.connection.flatMap({ URL(string: $0.baseURL)?.appendingPathComponent("v1").absoluteString }) {
        model.registeredLLMs.removeBridgeModels(exceptEndpoint: endpoint)
      }
      code = ""
      message = "Bridgeに接続しました。"
    } catch {
      message = BridgeStore.message(for: error)
    }
  }
}

private struct BridgeAgentListView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = BridgeStore.shared
  @State private var notice: String?

  var body: some View {
    let agents = store.availableAgents
    MemoraForm {
      if agents.isEmpty {
        Section {
          Text(store.capabilities == nil ? "接続状態を確認しています…" : "Bridgeから情報を取得できませんでした。起動しているか確認してください。")
            .foregroundStyle(.secondary)
        }
      } else {
        Section {
          ForEach(Array(agents.enumerated()), id: \.offset) { _, agent in
            NavigationLink {
              BridgeAgentModelsView(agent: agent)
            } label: {
              HStack(spacing: MemoraSpacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                  Text(agent.name).foregroundStyle(.primary)
                  Text(agent.available ? "利用できます" : "利用できません")
                    .font(.caption)
                    .foregroundStyle(agent.available ? Color.secondary : Color.red)
                  if let reason = agent.reason {
                    Text(reason).font(.caption2).foregroundStyle(.secondary)
                  }
                }
                Spacer()
                Text("\(agent.models.count)モデル").font(.caption).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
      if let notice {
        Section { Text(notice).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle("エージェントとモデル")
    .memoraBackButton()
    .onAppear { Task { await store.refresh() } }
  }
}

private struct BridgeAgentModelsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var notice: String?
  let agent: BridgeAgentCapability

  var body: some View {
    MemoraForm {
      Section {
        ForEach(agent.models, id: \.self) { modelID in
          Button {
            add(modelID)
          } label: {
            HStack {
              VStack(alignment: .leading, spacing: 3) {
                Text(modelID).foregroundStyle(.primary)
                if isRegistered(modelID) {
                  Text("登録済み").font(.caption).foregroundStyle(.secondary)
                }
              }
              Spacer()
              Image(icon: isRegistered(modelID) ? .checkmark : .plus, size: 16)
                .foregroundStyle(MemoraPalette.textPrimary)
            }
            .frame(minHeight: 44)
          }
          .disabled(!agent.available)
        }
      } header: {
        Text(agent.name)
      } footer: {
        Text(agent.available
          ? "選んだモデルはMemoraの登録済みモデルに追加されます。Bridgeが停止していると実行できません。"
          : (agent.reason ?? "このエージェントは利用できません。"))
      }
      if let notice {
        Section { Text(notice).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle(agent.name)
    .memoraBackButton()
  }

  private func isRegistered(_ modelID: String) -> Bool {
    let id = modelID == agent.id ? agent.id : "\(agent.id):\(modelID)"
    return model.registeredLLMs.models.contains { $0.modelID == id && $0.endpoint != nil }
  }

  private func add(_ modelID: String) {
    guard agent.available, let registered = BridgeStore.shared.registeredLLM(agent: agent, model: modelID) else {
      notice = "このモデルは現在利用できません。"
      return
    }
    if model.registeredLLMs.save(registered) {
      notice = "「\(registered.name)」を登録しました。"
    } else {
      notice = "同じモデルがすでに登録されています。"
    }
  }
}

private extension RegisteredLLMStore {
  func removeBridgeModels() {
    for value in models where value.credentialAccount == BridgeStore.tokenAccount {
      remove(value.id)
    }
  }

  func removeBridgeModels(exceptEndpoint: String) {
    for value in models where value.credentialAccount == BridgeStore.tokenAccount
      && value.endpoint?.absoluteString != exceptEndpoint {
      remove(value.id)
    }
  }
}
