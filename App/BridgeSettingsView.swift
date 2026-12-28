import SwiftUI
import UIKit

private enum BridgeQRConnectionState: Equatable {
  case idle
  case connecting
  case connected
  case failed(String)
}

struct BridgeSettingsView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var store = BridgeStore.shared
  @State private var share = BridgeShareSettingsStore.shared
  @State private var baseURL = ""
  @State private var code = ""
  @State private var fingerprint = ""
  @State private var deviceName = UIDevice.current.name
  @State private var isScannerPresented = false
  @State private var showsManualEntry = false
  @State private var isDisconnectPresented = false
  @State private var isTesting = false
  @State private var qrConnection: BridgeQRConnectionState = .idle
  @State private var message: String?
  @State private var hasCelebrated = false

  var body: some View {
    Group {
      if let connection = store.connection {
        connectedScreen(connection)
      } else {
        unconnected
      }
    }
    .navigationTitle("Memora Bridge")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .memoraScreenEntrance()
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
    .onChange(of: store.connection?.baseURL) { _, value in
      guard value != nil, !hasCelebrated else { return }
      hasCelebrated = true
      InteractionFeedback.shared.send(.success)
    }
    .sheet(isPresented: $isScannerPresented) {
      NavigationStack {
        BridgeQRScannerView { scanned in
          baseURL = scanned.url
          code = scanned.code
          fingerprint = scanned.fingerprint ?? ""
          isScannerPresented = false
          Task { await connectFromQR(scanned) }
        }
        .ignoresSafeArea()
        .navigationTitle("QRコード")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) { isScannerPresented = false }
          }
        }
      }
    }
    .sheet(isPresented: $showsManualEntry) {
      manualEntrySheet
    }
    .confirmationDialog("Bridgeとの接続を解除しますか？", isPresented: $isDisconnectPresented, titleVisibility: .visible) {
      Button("接続を解除", role: .destructive) {
        store.disconnect()
        model.registeredLLMs.removeBridgeModels()
        qrConnection = .idle
        hasCelebrated = false
        message = "Bridgeとの接続を解除しました。登録済みのBridgeモデルも削除しました。"
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("iPhoneの記録は削除されません。Mac側でBridgeを停止する場合は、Bridgeのプロセスも終了してください。")
    }
  }

  private var unconnected: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack(spacing: 0) {
          Spacer(minLength: MemoraSpacing.section)

          MemoraLivingIllustration(illustration: .mac)
            .frame(maxWidth: 232)
            .memoraEnter()

          Text("Macとつなぐ")
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
            .padding(.top, MemoraSpacing.xl)

          Text("MacのBridge画面に出るQRコードを\n読み取ると、すぐに使えます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .lineSpacing(MemoraSpacing.xs)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, MemoraSpacing.xs)
            .memoraEnter()

          unconnectedStatus
            .padding(.top, MemoraSpacing.lg)

          if let message {
            Text(message)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
              .padding(.top, MemoraSpacing.md)
              .accessibilityIdentifier("bridge.message")
          }

          Spacer(minLength: MemoraSpacing.section)

          Button {
            qrConnection = .idle
            isScannerPresented = true
          } label: {
            Text(qrButtonTitle)
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 48))
          .disabled(store.isWorking)
          .accessibilityIdentifier("bridge.qr.scan")
          .memoraEnter()

          Button("手で入力する") {
            message = nil
            showsManualEntry = true
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .padding(.top, MemoraSpacing.xs)
          .memoraEnter()
        }
        .frame(minHeight: proxy.size.height, alignment: .top)
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.bottom, MemoraSpacing.md)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
    .background(MemoraPalette.background)
  }

  @ViewBuilder
  private var unconnectedStatus: some View {
    switch qrConnection {
    case .idle:
      EmptyView()
    case .connecting:
      HStack(spacing: MemoraSpacing.sm) {
        MemoraSpinner(size: 16, color: MemoraPalette.textSecondary)
        Text("接続しています…")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .accessibilityIdentifier("bridge.qr.connecting")
    case .connected:
      Label("接続しました", icon: .checkmark)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    case .failed(let reason):
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text("接続できませんでした")
          .font(MemoraTypography.metadata.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(reason)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text("QRコードを読み直してください。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("bridge.qr.failed")
    }
  }

  private var manualEntrySheet: some View {
    NavigationStack {
      MemoraForm {
        Section {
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
        } footer: {
          MemoraFormFooter {
          Text("MacのMemora Bridgeの画面に出る値を使います。コードは短時間だけ有効です。接続後は証明書を固定し、HTTPでは接続しません。")

          }
        }

        Section {
          Button {
            Task {
              await connect()
              if store.connection != nil { showsManualEntry = false }
            }
          } label: {
            HStack(spacing: MemoraSpacing.sm) {
              if store.isWorking { MemoraSpinner(color: MemoraPalette.actionLabel) }
              Text(store.isWorking ? "接続しています…" : "接続")
            }
            .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 48))
          .disabled(store.isWorking || baseURL.isEmpty || code.isEmpty)

          if let message {
            Text(message)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("bridge.manual.message")
          }
        }
      }
      .navigationTitle("手で入力する")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { showsManualEntry = false }
        }
      }
    }
    .memoraScreenEntrance()
  }

  private func connectedScreen(_ connection: BridgeConnection) -> some View {
    MemoraForm {
      if qrConnection == .connected {
        Section {
          VStack(spacing: MemoraSpacing.md) {
            MemoraDoneFlower(width: 160)
            Text("接続できました")
              .memoraDrawingTitle()
              .foregroundStyle(MemoraPalette.textPrimary)
              .memoraTitleReveal()
          }
          .frame(maxWidth: .infinity)
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
          .memoraEnter()
        }
      }
      connected(connection)
      if let message {
        Section {
          Text(message)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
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
        MemoraFormFooter {
        Text("証明書は接続時に固定されています。URLが変わった場合は接続を解除して再ペアリングしてください。")

        }
      }

      if store.capabilities == nil, let error = store.lastError {
        Section {
          Text(error)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        } footer: {
          MemoraFormFooter {
          Text("記録はこのiPhoneに残っています。")

          }
        }
      }

      Section {
        NavigationLink { BridgeAgentListView() } label: {
          LabeledContent {
            Text(modelSummary).foregroundStyle(MemoraPalette.textSecondary)
          } label: {
            SettingsLabel("使うAIを選ぶ", icon: .cpu)
          }
        }
        .accessibilityIdentifier("bridge.choose.ai")
        NavigationLink { BridgeSharingView() } label: {
          LabeledContent {
            Text(share.settings.isEnabled ? "オン" : "オフ")
              .foregroundStyle(MemoraPalette.textSecondary)
          } label: {
            SettingsLabel("共有するデータ", icon: .externaldrive)
          }
        }
        Button {
          Task { await testConnection() }
        } label: {
          HStack {
            if isTesting { MemoraSpinner() }
            SettingsLabel(isTesting ? "接続を確認しています…" : "接続テスト", icon: .checkmarkCircle)
          }
        }
        .disabled(store.isWorking || isTesting)
        Button { Task { await store.refresh() } } label: {
          SettingsLabel("更新", icon: .arrowClockwise)
        }
        .disabled(store.isWorking)
      } header: {
        MemoraFormHeader {
          Text("外部AI")
        }
      } footer: {
        MemoraFormFooter {
        Text("登録したモデルは「使うAI」の登録済みモデル、Ask AI、要約のモデル選択に表示されます。Bridgeが停止していると実行できません。")

        }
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
      message = "接続を確認できました（\(result)）。"
    } catch {
      message = "接続を確認できませんでした：\(BridgeStore.message(for: error))"
    }
  }

  private func connect() async {
    message = nil
    qrConnection = .idle
    do {
      try await store.connect(baseURL: baseURL, fingerprint: fingerprint, code: code, deviceName: deviceName)
      if let endpoint = store.connection.flatMap({ URL(string: $0.baseURL)?.appendingPathComponent("v1").absoluteString }) {
        model.registeredLLMs.removeBridgeModels(exceptEndpoint: endpoint)
      }
      code = ""
      qrConnection = .connected
      message = "Bridgeに接続しました。"
    } catch {
      message = BridgeStore.message(for: error)
    }
  }

  /// A scanned Bridge QR connects immediately, without a second tap. Status is
  /// shown below the QR control; a failure re-enables scanning.
  private func connectFromQR(_ scanned: BridgeQRCode) async {
    guard !store.isWorking, !isTesting else { return }
    guard scanned.isValidBridgeQR else {
      qrConnection = .failed("MemoraのQRコードではありません")
      return
    }
    message = nil
    qrConnection = .connecting
    do {
      try await store.connect(baseURL: scanned.url, fingerprint: scanned.fingerprint ?? "",
                             code: scanned.code, deviceName: deviceName)
      if let endpoint = store.connection.flatMap({ URL(string: $0.baseURL)?.appendingPathComponent("v1").absoluteString }) {
        model.registeredLLMs.removeBridgeModels(exceptEndpoint: endpoint)
      }
      code = ""
      qrConnection = .connected
      message = "Bridgeに接続しました。「使うAIを選ぶ」から使うモデルを選んでください。"
    } catch {
      let reason = BridgeStore.message(for: error)
      qrConnection = .failed(reason)
      message = "Bridgeに接続できませんでした：\(reason)"
    }
  }

  private var qrButtonTitle: String {
    if case .failed = qrConnection { return "もう一度QRコードを読み取る" }
    return "QRコードを読み取る"
  }
}

private struct BridgeAgentListView: View {
  @Environment(MemoraModel.self) private var model
  @State private var store = BridgeStore.shared
  @State private var query = ""
  @State private var notice: String?
  @State private var frequentCounts: [String: Int] = [:]
  @FocusState private var isSearchFocused: Bool
  private let frequentDefaultsKey = "memora.bridge.frequentModels"

  var body: some View {
    let agents = store.availableAgents
    let usable = agents.filter { $0.available && !$0.models.isEmpty }
    let unavailable = agents.filter { !$0.available || $0.models.isEmpty }
    MemoraForm {
      if agents.isEmpty {
        Section {
          Text(store.capabilities == nil
            ? "接続状態を確認しています…"
            : "Bridgeから情報を取得できませんでした。MacでBridgeが起動しているか確認してください。")
            .foregroundStyle(.secondary)
        }
      }
      if usable.isEmpty && !agents.isEmpty {
        Section {
          MemoraEmptyNote("利用できるAIがありません。MacでCLIのインストールとログインを済ませてください。")
        }
      }
      ForEach(usable) { agent in
        let models = visibleModels(for: agent)
        Section {
          if agent.id == "opencode" {
            HStack(spacing: 8) {
              Image(icon: .magnifyingglass, size: 14).foregroundStyle(.secondary)
              TextField("OpenCodeのモデルを検索", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isSearchFocused)
            }
            .accessibilityIdentifier("bridge.opencode.search")
          }
          if models.isEmpty {
            MemoraEmptyNote("一致するモデルがありません")
          }
          ForEach(models, id: \.self) { modelID in
            modelRow(agent: agent, modelID: modelID)
          }
        } header: {
          MemoraFormHeader {
            HStack {
              Text(agent.name)
              Spacer()
              Text("\(agent.models.count)モデル").font(MemoraTypography.metadata).foregroundStyle(.secondary)
            }
          }
        } footer: {
          MemoraFormFooter {
          if agent.id == "claude-code" {
            Text("Claude CodeはAPIキー課金です。Claudeサブスクリプションのログインは使いません。Macで `node src/main.js claude-key set` を実行してキーを入力するか、環境変数 `ANTHROPIC_API_KEY` を設定してください。選択するとこのモデルを「使うAI」に設定します。上限が未確認の場合は「使うAI」の詳細設定 › モデルの上限で指定できます。")
          } else {
            Text("選ぶと登録し、このiPhoneの「使うAI」に設定します。上限が未確認の場合は「使うAI」の詳細設定 › モデルの上限で指定できます。Bridgeが停止していると実行できません。")
          }

          }
        }
      }
      if !unavailable.isEmpty {
        Section {
          ForEach(unavailable) { agent in
            HStack(alignment: .center, spacing: MemoraSpacing.sm) {
              VStack(alignment: .leading, spacing: 3) {
                Text(agent.name).foregroundStyle(.primary)
                Text(agent.nextAction)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(.secondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              Spacer(minLength: 0)
            }
            .memoraFormRow()
            .accessibilityElement(children: .combine)
          }
        } header: {
          MemoraFormHeader {
            Text("利用できないAI")
          }
        } footer: {
          MemoraFormFooter {
          Text("表示された準備をMacで済ませ、Bridgeを起動したままこの画面を開き直してください。")

          }
        }
      }
      if let notice {
        Section { Text(notice).font(.footnote).foregroundStyle(.secondary) }
      }
    }
    .navigationTitle("使うAIを選ぶ")
    .memoraBackButton()
    .onAppear {
      frequentCounts = UserDefaults.standard.dictionary(forKey: frequentDefaultsKey) as? [String: Int] ?? [:]
      Task { await store.refresh() }
    }
    .refreshable { await store.refresh() }
  }

  @ViewBuilder
  private func modelRow(agent: BridgeAgentCapability, modelID: String) -> some View {
    let selected = isSelected(agent: agent, modelID: modelID)
    Button {
      select(agent: agent, modelID: modelID)
    } label: {
      HStack(alignment: .center, spacing: 10) {
        VStack(alignment: .leading, spacing: 3) {
          Text(modelTitle(agent: agent, modelID: modelID))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
          Text(limitText(agent: agent, modelID: modelID))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
          if selected {
            Text("使用中").font(MemoraTypography.metadata).foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 0)
        Image(icon: selected ? .checkmark : .plus, size: 16)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .memoraFormRow()
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!agent.available)
    .accessibilityIdentifier("bridge.model.\(agent.id)")
  }

  private func modelTitle(agent: BridgeAgentCapability, modelID: String) -> String {
    modelID == agent.id ? agent.name : modelID
  }

  private func limitText(agent: BridgeAgentCapability, modelID: String) -> String {
    guard let limit = agent.limit(for: modelID) else { return "上限が未確認" }
    return limit.displayText
  }

  private func visibleModels(for agent: BridgeAgentCapability) -> [String] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    var models = agent.models
    if agent.id == "opencode" {
      let indexed = models.enumerated()
      models = indexed.sorted { lhs, rhs in
        let left = frequentCounts[frequentKey(agent.id, lhs.element)] ?? 0
        let right = frequentCounts[frequentKey(agent.id, rhs.element)] ?? 0
        if left != right { return left > right }
        return lhs.offset < rhs.offset
      }.map(\.element)
    }
    guard agent.id == "opencode", !trimmed.isEmpty else { return models }
    return models.filter { $0.localizedCaseInsensitiveContains(trimmed) }
  }

  private func frequentKey(_ agentID: String, _ modelID: String) -> String {
    "\(agentID):\(modelID)"
  }

  private func recordFrequent(_ agentID: String, _ modelID: String) {
    let key = frequentKey(agentID, modelID)
    frequentCounts[key, default: 0] += 1
    UserDefaults.standard.set(frequentCounts, forKey: frequentDefaultsKey)
  }

  private func existingRegistration(agent: BridgeAgentCapability, modelID: String) -> RegisteredLLM? {
    let id = BridgeStore.modelIdentifier(agent: agent, model: modelID)
    return model.registeredLLMs.models.first {
      $0.modelID == id && $0.endpoint != nil && $0.credentialAccount == BridgeStore.tokenAccount
    }
  }

  private func isSelected(agent: BridgeAgentCapability, modelID: String) -> Bool {
    guard let existing = existingRegistration(agent: agent, modelID: modelID) else { return false }
    return model.registeredLLMs.selectedID == existing.id
  }

  private func select(agent: BridgeAgentCapability, modelID: String) {
    guard agent.available, let registered = BridgeStore.shared.registeredLLM(agent: agent, model: modelID) else {
      notice = "このモデルは現在利用できません。"
      return
    }
    let target: RegisteredLLM
    if let existing = existingRegistration(agent: agent, modelID: modelID) {
      target = existing
    } else if model.registeredLLMs.save(registered) {
      target = registered
    } else {
      notice = "このモデルを登録できませんでした。"
      return
    }
    model.registeredLLMs.select(target.id)
    recordFrequent(agent.id, modelID)
    notice = "「\(target.name)」を「使うAI」に設定しました。"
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
