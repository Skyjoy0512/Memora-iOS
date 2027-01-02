import CryptoKit
import Foundation
import Observation

struct BridgeConnection: Codable, Hashable, Sendable {
  var baseURL: String
  var fingerprint: String
  var deviceID: String
  var name: String
  var workspaceID: String
  var bridgeVersion: String?
  var lastConnectedAt: Date
}

typealias BridgeModelLimit = ModelReportedLimit

struct BridgeAgentCapability: Codable, Hashable, Identifiable, Sendable {
  var id: String
  var name: String
  var available: Bool
  var reason: String?
  var models: [String]
  var modelLimits: [String: BridgeModelLimit]? = nil

  func limit(for model: String) -> BridgeModelLimit? {
    modelLimits?[model]
  }

  /// The single-line next action shown for an unusable agent.
  var nextAction: String {
    BridgeAgentReasonGuide.message(for: reason, agentID: id)
  }
}

enum BridgeAgentReasonGuide {
  static func message(for reason: String?, agentID: String) -> String {
    let value = (reason ?? "").lowercased()
    if value.contains("not-installed") {
      switch agentID {
      case "opencode": return "OpenCodeがありません。Macで `npm install -g opencode-ai` を実行してください。"
      case "codex": return "Codexがありません。Macで `npm install -g @openai/codex` を実行してください。"
      default: return "Claude Codeがありません。Macで `npm install -g @anthropic-ai/claude-code` を実行してください。"
      }
    }
    if value.contains("codex-not-authenticated") {
      return "Codexに未ログインです。Macで `codex login` を実行してください。"
    }
    if value.contains("anthropic-api-key") || value.contains("subscription-oauth") {
      return "Claude CodeはAPIキーが必要です。Macで `node src/main.js claude-key set` を実行し、表示されない入力欄にキーを入力してください（環境変数 `ANTHROPIC_API_KEY` でも設定できます。サブスクリプションのログインは使いません）。"
    }
    if value.contains("opencode-unavailable") {
      return "OpenCodeを起動できませんでした。Macで `opencode` の設定とAIサービス認証を確認してください。"
    }
    if value.contains("no-opencode-models") {
      return "OpenCodeのモデルがありません。Macで `opencode auth login` を実行し、AIサービスを設定してください。"
    }
    if value.isEmpty { return "このAIは現在利用できません。Macで設定を確認してください。" }
    return "このAIは現在利用できません（\(reason ?? "")）。Macで設定を確認してください。"
  }
}

struct BridgeMirrorStatus: Codable, Hashable, Sendable {
  var workspaceID: String
  var lastSyncedAt: String?
  var expiresAt: String?
  var items: Int
  var expired: Bool
  var sharingEnabled: Bool?
  var policyRevision: Int?
  var active: Bool?
}

struct BridgeCapabilities: Codable, Hashable, Sendable {
  var version: String
  var protocolVersion: Int?
  var agents: [BridgeAgentCapability]
  var mirror: BridgeMirrorStatus?

  private enum CodingKeys: String, CodingKey {
    case version
    case protocolVersion = "protocol"
    case agents
    case mirror
  }
}

struct BridgeSnapshotResult: Codable, Sendable {
  var accepted: Int
  var deleted: Int
  var syncedAt: String
  var syncID: String?
  var policyRevision: Int?
  var generation: Int?
  var alreadyFinalized: Bool?
}

struct BridgePairingResult: Codable, Sendable {
  var deviceID: String
  var token: String
  var name: String
  var workspaceID: String
  var baseURL: String?
}

@MainActor
@Observable
final class BridgeStore {
  static let shared = BridgeStore()
  nonisolated static let tokenAccount = LLMSelection.bridgeCredentialAccount

  private(set) var connection: BridgeConnection?
  private(set) var capabilities: BridgeCapabilities?
  private(set) var lastError: String?
  private(set) var isWorking = false

  private static let connectionKey = "memora.bridge.connection.v1"
  private static let syncSessionKey = "memora.bridge.sync.session.v1"
  private static let manifestFileName = "manifest.json"
  private var storedSyncSession: BridgeSyncSession?
  private var manifest: BridgeSyncManifest?
  private var policyEnforcementActive = false

  init() {
    ModelCapabilityRegistry.bridgeRefresher = {
      await BridgeStore.shared.refreshCapabilitiesIfNeeded()
    }
    if let data = UserDefaults.standard.data(forKey: Self.connectionKey),
       let saved = try? JSONDecoder().decode(BridgeConnection.self, from: data) {
      connection = saved
      if let host = URL(string: saved.baseURL)?.host {
        BridgeTrustStore.shared.add(host: host, fingerprint: saved.fingerprint)
      }
      if let syncData = UserDefaults.standard.data(forKey: Self.syncSessionKey) {
        storedSyncSession = try? JSONDecoder().decode(BridgeSyncSession.self, from: syncData)
      }
      manifest = loadManifest()
      Task { await refresh() }
    } else {
      UserDefaults.standard.removeObject(forKey: Self.syncSessionKey)
      clearManifest()
    }
  }

  var isConnected: Bool {
    connection != nil && !(KeychainStore.string(forKey: Self.tokenAccount) ?? "").isEmpty
  }

  var availableAgents: [BridgeAgentCapability] {
    capabilities?.agents ?? []
  }

  func connect(baseURL text: String, fingerprint: String, code: String, deviceName: String) async throws {
    guard !isWorking else { return }
    isWorking = true
    lastError = nil
    defer { isWorking = false }
    let base = try normalizedBaseURL(text)
    let normalizedFingerprint = BridgeTrustStore.normalize(fingerprint)
    guard base.scheme == "https" || isLoopback(base) else {
      throw BridgeError.insecureURL
    }
    if base.scheme == "https" && normalizedFingerprint.isEmpty {
      throw BridgeError.missingFingerprint
    }
    guard code.range(of: #"^\d{8}$"#, options: .regularExpression) != nil else {
      throw BridgeError.invalidCode
    }
    let client = BridgeHTTPClient(baseURL: base, fingerprint: normalizedFingerprint)
    let result: BridgePairingResult = try await client.send(
      path: "/v1/pairing/complete",
      method: "POST",
      body: ["code": code, "deviceName": deviceName]
    )
    guard result.token.count >= 24 else { throw BridgeError.invalidResponse }
    guard KeychainStore.set(result.token, forKey: Self.tokenAccount) else {
      throw BridgeError.keychain
    }
    let saved = BridgeConnection(
      baseURL: base.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
      fingerprint: normalizedFingerprint,
      deviceID: result.deviceID,
      name: result.name,
      workspaceID: result.workspaceID,
      bridgeVersion: nil,
      lastConnectedAt: .now
    )
    connection = saved
    if let host = base.host {
      BridgeTrustStore.shared.add(host: host, fingerprint: normalizedFingerprint)
    }
    persist(saved)
    clearSyncSession()
    clearManifest()
    BridgeShareSettingsStore.shared.connectionDidChange()
    await refresh()
  }

  func refresh() async {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL) else {
      isWorking = false
      return
    }
    isWorking = true
    defer { isWorking = false }
    do {
      let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
      let value: BridgeCapabilities = try await client.send(
        path: "/v1/capabilities", method: "GET", token: token
      )
      capabilities = value
      publishReportedLimits(value)
      let settingsStore = BridgeShareSettingsStore.shared
      let current = settingsStore.settings
      if current.pendingRemoval {
        let result: BridgeMirrorStatus = try await client.send(
          path: "/v1/mirror/disable", method: "POST", token: token,
          body: ["revision": current.policyRevision]
        )
        settingsStore.confirmRemoval(serverRevision: result.policyRevision ?? current.policyRevision)
        updateMirror(result)
      } else if current.isEnabled && current.folderSelection != .none && current.pendingRevocation {
        let result: BridgeMirrorStatus = try await client.send(
          path: "/v1/mirror/disable", method: "POST", token: token,
          body: ["revision": current.policyRevision]
        )
        settingsStore.confirmRevocation(serverRevision: result.policyRevision ?? current.policyRevision)
        updateMirror(result)
      }
      let updated = BridgeConnection(
        baseURL: connection.baseURL, fingerprint: connection.fingerprint,
        deviceID: connection.deviceID, name: connection.name,
        workspaceID: connection.workspaceID, bridgeVersion: value.version,
        lastConnectedAt: .now
      )
      self.connection = updated
      persist(updated)
      lastError = nil
    } catch {
      lastError = Self.message(for: error)
    }
  }

  nonisolated static func message(for error: Error) -> String {
    BridgeError.message(for: error)
  }

  func disconnect() {
    if let host = connection.flatMap({ URL(string: $0.baseURL)?.host }) {
      BridgeTrustStore.shared.remove(host: host)
    }
    _ = KeychainStore.set(nil, forKey: Self.tokenAccount)
    connection = nil
    capabilities = nil
    ModelCapabilityRegistry.updateReportedLimits([:])
    lastError = nil
    isWorking = false
    UserDefaults.standard.removeObject(forKey: Self.connectionKey)
    clearSyncSession()
    clearManifest()
  }

  nonisolated static func modelIdentifier(agent: BridgeAgentCapability, model: String) -> String {
    let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed == agent.id ? agent.id : "\(agent.id):\(trimmed)"
  }

  nonisolated static func registeredModelName(agent: BridgeAgentCapability, model: String) -> String {
    let modelLabel = model == agent.id ? agent.name : "\(agent.name) · \(model)"
    return "Memora Bridge · \(modelLabel)"
  }

  func capability(for agentID: String, model: String) -> BridgeModelLimit? {
    guard let agent = availableAgents.first(where: { $0.id == agentID }) else { return nil }
    return agent.limit(for: model)
  }

  /// The per-model limit the current Bridge reported, if this is a Bridge model.
  func modelLimit(for llm: LLMSelection) -> BridgeModelLimit? {
    guard llm.isBridge, llm.credentialAccount == Self.tokenAccount,
          llm.endpoint != nil else { return nil }
    let pieces = llm.modelID.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
    let agentID = pieces.first.map(String.init) ?? ""
    guard let agent = availableAgents.first(where: { $0.id == agentID }) else { return nil }
    let model = pieces.count > 1 ? String(pieces[1]) : agentID
    return agent.limit(for: model)
  }

  func testConnection() async throws -> String {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL), let agent = availableAgents.first(where: \.available),
          let model = agent.models.first else {
      throw BridgeError.server("利用可能なAIエージェントがありません。")
    }
    let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
    let data = try await client.sendData(
      path: "/v1/chat/completions", method: "POST", token: token,
      body: [
        "model": Self.modelIdentifier(agent: agent, model: model),
        "stream": false,
        "messages": [
          ["role": "system", "content": "This is a Memora Bridge connection test. Reply with exactly OK."],
          ["role": "user", "content": "Reply with exactly OK."]
        ]
      ]
    )
    struct Completion: Decodable {
      struct Choice: Decodable {
        struct Message: Decodable { var content: String }
        var message: Message
      }
      var choices: [Choice]
    }
    guard let value = try? JSONDecoder().decode(Completion.self, from: data),
          let text = value.choices.first?.message.content else {
      throw BridgeError.invalidResponse
    }
    return String(text.prefix(200))
  }

  /// Enforce the persisted share policy against the Bridge. A policy change
  /// revokes the old mirror first, then rebuilds it with a strictly newer
  /// revision. Source deletion or privacy changes are detected from the
  /// snapshot digest and get the same revoke-and-rebuild treatment.
  func enforceSharingPolicy(model: MemoraModel, force: Bool = false) async throws {
    guard isConnected else { throw BridgeError.server("Bridgeに接続してください。") }
    while policyEnforcementActive {
      if Task.isCancelled { throw CancellationError() }
      try? await Task.sleep(for: .milliseconds(50))
    }
    policyEnforcementActive = true
    defer { policyEnforcementActive = false }
    var forceOnce = force
    for _ in 0..<6 {
      let store = BridgeShareSettingsStore.shared
      let settings = store.settings
      if !settings.isEnabled || settings.folderSelection == .none {
        if settings.pendingRemoval {
          let result = try await disableSharing(revision: settings.policyRevision, refreshAfter: false)
          store.confirmRemoval(serverRevision: result.policyRevision ?? settings.policyRevision)
          await refresh()
        }
        return
      }
      do {
        if store.settings.folderSelection == .none || !store.settings.isEnabled {
          continue
        }
        if store.settings.pendingRevocation {
          clearManifest()
          let current = store.settings
          let result = try await disableSharing(revision: current.policyRevision, refreshAfter: false)
          store.confirmRevocation(serverRevision: result.policyRevision ?? current.policyRevision)
          continue
        }
        let fullSnapshot = try BridgeMemorySnapshot.make(model: model, settings: store.settings)
        let fullDigest = BridgeSyncPlanner.snapshotDigest(fullSnapshot)
        let current = store.settings
        let revision = current.policyRevision
        let fullIDs = BridgeSyncPlanner.itemIDs(fullSnapshot)
        if let saved = manifest, saved.policyRevision == revision {
          let removed = Set(saved.itemSignatures.keys).subtracting(fullIDs)
          if !removed.isEmpty {
            clearManifest()
            store.requestContentPolicyRefresh()
            continue
          }
        } else if manifest != nil {
          clearManifest()
        }
        let forceThisPass = forceOnce
        forceOnce = false
        let digestChanged = current.lastSyncedDigest != fullDigest || manifest?.digest != fullDigest
        let shouldSync = current.pendingSync || forceThisPass || digestChanged
        if shouldSync {
          let delta = forceThisPass ? nil : BridgeSyncPlanner.deltaSnapshot(full: fullSnapshot, manifest: manifest)
          if let delta {
            do {
              let result = try await syncMemory(delta)
              guard let generation = result.generation, generation > 0 else {
                clearManifest()
                throw BridgeError.server("delta-base-mismatch")
              }
              let updated = BridgeSyncPlanner.manifest(from: fullSnapshot, generation: generation, revision: revision)
              storeManifest(updated)
              if store.markSynced(digest: fullDigest, revision: revision) {
                await refresh()
                return
              }
              continue
            } catch let error as BridgeError where Self.serverCode(error) == "delta-base-mismatch" {
              clearManifest()
              let result = try await syncMemory(fullSnapshot)
              let generation = result.generation ?? 0
              if generation > 0 {
                storeManifest(BridgeSyncPlanner.manifest(from: fullSnapshot, generation: generation, revision: revision))
              } else {
                clearManifest()
              }
              if store.markSynced(digest: fullDigest, revision: revision) {
                await refresh()
                return
              }
              continue
            }
          } else if manifest?.digest == fullDigest, (manifest?.generation ?? 0) > 0 {
            if store.markSynced(digest: fullDigest, revision: revision) {
              await refresh()
              return
            }
            continue
          } else {
            let result = try await syncMemory(fullSnapshot)
            let generation = result.generation ?? 0
            if generation > 0 {
              storeManifest(BridgeSyncPlanner.manifest(from: fullSnapshot, generation: generation, revision: revision))
            } else {
              clearManifest()
            }
            if store.markSynced(digest: fullDigest, revision: revision) {
              await refresh()
              return
            }
            continue
          }
        }
        return
      } catch BridgeError.policyChanged {
        continue
      } catch let error as BridgeError {
        if let code = Self.serverCode(error),
           ["stale-share-policy", "sharing-disabled", "stale-sync-session"].contains(code) {
          await refresh()
          let serverRevision = capabilities?.mirror?.policyRevision ?? 0
          store.requestRevisionRecovery(serverRevision: serverRevision)
          continue
        }
        store.markSyncFailed()
        throw error
      } catch {
        store.markSyncFailed()
        throw error
      }
    }
    if BridgeShareSettingsStore.shared.settings.isEnabled {
      BridgeShareSettingsStore.shared.markSyncFailed()
      throw BridgeError.policyChanged
    }
  }

  func syncMemory(_ snapshot: [String: Any]) async throws -> BridgeSnapshotResult {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL) else {
      throw BridgeError.server("Bridgeに接続してください。")
    }
    let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
    var lastError: Error?
    for attempt in 0..<4 {
      if Task.isCancelled { throw CancellationError() }
      do {
        return try await performSync(snapshot, client: client, token: token, connection: connection)
      } catch let error as BridgeError {
        if case .policyChanged = error { throw error }
        lastError = error
        guard attempt < 3, Self.isRetryable(error) else { throw error }
        let delay = min(8.0, 0.5 * pow(2.0, Double(attempt)))
        try? await Task.sleep(for: .seconds(delay))
      } catch is CancellationError {
        throw CancellationError()
      } catch {
        lastError = error
        guard attempt < 3 else { throw error }
        let delay = min(8.0, 0.5 * pow(2.0, Double(attempt)))
        try? await Task.sleep(for: .seconds(delay))
      }
    }
    throw lastError ?? BridgeError.invalidResponse
  }

  private func performSync(_ snapshot: [String: Any], client: BridgeHTTPClient,
                           token: String, connection: BridgeConnection) async throws -> BridgeSnapshotResult {
    let items = snapshot["items"] as? [[String: Any]] ?? []
    let rawDeleted = snapshot["deletedIDs"] as? [String] ?? []
    var seenDeleted = Set<String>()
    let deletedIDs = rawDeleted.filter { seenDeleted.insert($0).inserted }
    let plan = BridgeSyncPlanner.makePlan(items: items, deletedIDs: deletedIDs)
    let policy = snapshot["sharePolicy"] as? [String: Any] ?? ["enabled": true, "revision": 1]
    let policyRevision = policy["revision"] as? Int ?? 1
    let digest = BridgeSyncPlanner.snapshotDigest(snapshot)
    let syncedAt = snapshot["syncedAt"] as? String ?? ISO8601DateFormatter().string(from: .now)
    let expiresAt = snapshot["expiresAt"] as? String ?? ""

    func makeSession() -> BridgeSyncSession {
      BridgeSyncSession(
        syncID: UUID().uuidString, workspaceID: connection.workspaceID,
        baseURL: connection.baseURL, snapshotDigest: digest,
        policyRevision: policyRevision, totalBatches: plan.totalBatches,
        syncedAt: syncedAt, expiresAt: expiresAt, sentSequences: [], createdAt: .now
      )
    }

    var session: BridgeSyncSession
    var fresh = false
    if let stored = storedSyncSession,
       stored.workspaceID == connection.workspaceID,
       stored.baseURL == connection.baseURL,
       stored.snapshotDigest == digest,
       stored.policyRevision == policyRevision,
       stored.totalBatches == plan.totalBatches,
       !stored.syncID.isEmpty {
      session = stored
    } else {
      session = makeSession()
      storedSyncSession = session
      persistSyncSession()
      fresh = true
    }

    for restart in 0..<2 {
      do {
        try ensurePolicyRevision(policyRevision)
        var alreadyFinalized = false
        var received = Set<Int>()
        do {
          var startBody: [String: Any] = [
            "syncID": session.syncID,
            "totalBatches": session.totalBatches,
            "syncedAt": session.syncedAt,
            "expiresAt": session.expiresAt,
            "sharePolicy": policy,
            "supersede": fresh || restart > 0
          ]
          if let mode = snapshot["mode"] as? String, mode == "delta" {
            startBody["mode"] = "delta"
            startBody["baseGeneration"] = snapshot["baseGeneration"] as? Int ?? 0
          }
          let data = try await client.sendData(
            path: "/v1/mirror/sync/start", method: "POST", token: token, body: startBody
          )
          let start: BridgeSyncStartResponse
          do { start = try JSONDecoder().decode(BridgeSyncStartResponse.self, from: data) }
          catch { throw BridgeError.invalidResponse }
          received = Set(start.receivedSequences ?? [])
        } catch let error as BridgeError {
          switch Self.serverCode(error) {
          case "sync-already-finalized":
            alreadyFinalized = true
          case "sync-not-found", "sync-expired", "sync-conflict":
            if restart == 0 {
              session = makeSession()
              storedSyncSession = session
              persistSyncSession()
              fresh = true
              continue
            }
            throw error
          default:
            throw error
          }
        }

        if !alreadyFinalized {
          for sequence in 0..<session.totalBatches where !received.contains(sequence) {
            try ensurePolicyRevision(policyRevision)
            let batchItems = plan.items(sequence: sequence)
            let batchDeleted = plan.deletions(sequence: sequence)
            var body: [String: Any] = [
              "syncID": session.syncID,
              "sequence": sequence,
              "items": batchItems
            ]
            if !batchDeleted.isEmpty { body["deletedIDs"] = batchDeleted }
            _ = try await client.sendData(
              path: "/v1/mirror/sync/batch", method: "POST", token: token, body: body
            )
            if !session.sentSequences.contains(sequence) {
              session.sentSequences.append(sequence)
              session.sentSequences.sort()
              storedSyncSession = session
              persistSyncSession()
            }
          }
        }
        try ensurePolicyRevision(policyRevision)
        let result: BridgeSnapshotResult = try await client.send(
          path: "/v1/mirror/sync/finalize", method: "POST", token: token,
          body: ["syncID": session.syncID]
        )
        clearSyncSession()
        await refresh()
        return result
      } catch let error as BridgeError {
        if case .policyChanged = error { throw error }
        let code = Self.serverCode(error)
        if let code, restart == 0,
           ["sync-not-found", "sync-expired", "sync-incomplete", "batch-conflict",
            "item-conflict", "stale-sync-session"].contains(code) {
          session = makeSession()
          storedSyncSession = session
          persistSyncSession()
          fresh = true
          continue
        }
        if let code, ["sync-not-found", "sync-expired", "batch-conflict",
                      "item-conflict", "sync-conflict", "sync-incomplete",
                      "stale-share-policy", "sharing-disabled"].contains(code) {
          clearSyncSession()
        }
        throw error
      }
    }
    throw BridgeError.invalidResponse
  }

  private func ensurePolicyRevision(_ revision: Int) throws {
    guard BridgeShareSettingsStore.shared.settings.policyRevision == revision else {
      throw BridgeError.policyChanged
    }
  }

  func disableSharing(revision: Int, refreshAfter: Bool = true) async throws -> BridgeMirrorStatus {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL) else {
      throw BridgeError.server("Bridgeに接続してください。")
    }
    clearSyncSession()
    clearManifest()
    let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
    let result: BridgeMirrorStatus = try await client.send(
      path: "/v1/mirror/disable", method: "POST", token: token, body: ["revision": revision]
    )
    updateMirror(result)
    if refreshAfter { await refresh() }
    return result
  }

  private func updateMirror(_ status: BridgeMirrorStatus) {
    if var current = capabilities {
      current.mirror = status
      capabilities = current
    }
  }

  /// Fetches capability limits once when a summary starts before the app has
  /// refreshed the Bridge. Failure leaves the existing conservative limits.
  func refreshCapabilitiesIfNeeded() async {
    guard capabilities == nil, connection != nil, !isWorking else { return }
    await refresh()
  }

  private func publishReportedLimits(_ value: BridgeCapabilities) {
    var limits: [String: ModelReportedLimit] = [:]
    for agent in value.agents {
      for model in agent.models {
        guard let limit = agent.limit(for: model) else { continue }
        let identifier = Self.modelIdentifier(agent: agent, model: model)
        limits["\(LLMProvider.openAI.rawValue):\(identifier)"] = limit
      }
    }
    ModelCapabilityRegistry.updateReportedLimits(limits)
  }

  func registeredLLM(agent: BridgeAgentCapability, model: String) -> RegisteredLLM? {
    guard let connection, let base = URL(string: connection.baseURL) else { return nil }
    let endpoint = base.appendingPathComponent("v1")
    let modelID = Self.modelIdentifier(agent: agent, model: model)
    return RegisteredLLM(
      provider: .openAI,
      modelID: modelID,
      name: Self.registeredModelName(agent: agent, model: model),
      endpoint: endpoint,
      credentialAccount: Self.tokenAccount,
      supportsToolCalling: false
    )
  }

  private static func serverCode(_ error: BridgeError) -> String? {
    if case .server(let message) = error { return message }
    return nil
  }

  private static func isRetryable(_ error: BridgeError) -> Bool {
    switch error {
    case .network:
      return true
    case .server(let message):
      return message == "rate_limited" || message == "request_failed"
    default:
      return false
    }
  }

  private func manifestURL() -> URL? {
    guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
      return nil
    }
    return base.appendingPathComponent("Memora/BridgeSync", isDirectory: true)
      .appendingPathComponent(Self.manifestFileName)
  }

  private func storeManifest(_ value: BridgeSyncManifest) {
    manifest = value
    guard let url = manifestURL() else { return }
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                              withIntermediateDirectories: true)
      let data = try JSONEncoder().encode(value)
      try data.write(to: url, options: [.atomic, .completeFileProtection])
    } catch {
      manifest = nil
    }
  }

  private func loadManifest() -> BridgeSyncManifest? {
    guard let url = manifestURL(), let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(BridgeSyncManifest.self, from: data)
  }

  private func clearManifest() {
    manifest = nil
    if let url = manifestURL() {
      try? FileManager.default.removeItem(at: url)
    }
  }

  private func persist(_ value: BridgeConnection) {
    if let data = try? JSONEncoder().encode(value) {
      UserDefaults.standard.set(data, forKey: Self.connectionKey)
    }
  }

  private func persistSyncSession() {
    if let session = storedSyncSession, let data = try? JSONEncoder().encode(session) {
      UserDefaults.standard.set(data, forKey: Self.syncSessionKey)
    } else {
      UserDefaults.standard.removeObject(forKey: Self.syncSessionKey)
      clearManifest()
    }
  }

  private func clearSyncSession() {
    storedSyncSession = nil
    UserDefaults.standard.removeObject(forKey: Self.syncSessionKey)
  }

  private func normalizedBaseURL(_ text: String) throws -> URL {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard var components = URLComponents(string: trimmed),
          let scheme = components.scheme?.lowercased(),
          ["https", "http"].contains(scheme),
          let host = components.host, !host.isEmpty else {
      throw BridgeError.invalidURL
    }
    components.scheme = scheme
    components.path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    components.query = nil
    components.fragment = nil
    guard let url = components.url else { throw BridgeError.invalidURL }
    return url
  }

  private func isLoopback(_ url: URL) -> Bool {
    guard url.scheme == "http", let host = url.host else { return false }
    return host == "127.0.0.1" || host == "localhost" || host == "::1"
  }
}

enum BridgeError: LocalizedError {
  case invalidURL
  case insecureURL
  case missingFingerprint
  case invalidCode
  case keychain
  case invalidResponse
  case server(String)
  case certificate
  case network(URLError.Code)
  case policyChanged

  static func message(for error: Error) -> String {
    if case BridgeError.network(let code) = error {
      return networkMessage(code)
    }
    if let bridge = error as? BridgeError, let message = bridge.errorDescription {
      return message
    }
    if let urlError = error as? URLError {
      return networkMessage(urlError.code)
    }
    return "Bridgeと通信できませんでした。もう一度お試しください。"
  }

  private static func networkMessage(_ code: URLError.Code) -> String {
    switch code {
    case .cannotConnectToHost, .cannotFindHost, .timedOut, .networkConnectionLost,
         .notConnectedToInternet, .dnsLookupFailed:
      return "Bridgeに接続できませんでした。MacでBridgeが起動しているか確認してください。"
    case .secureConnectionFailed, .serverCertificateUntrusted,
         .serverCertificateHasBadDate, .serverCertificateNotYetValid,
         .serverCertificateHasUnknownRoot:
      return "Bridgeの証明書を確認できませんでした。接続を解除して再ペアリングしてください。"
    default:
      return "Bridgeと通信できませんでした。もう一度お試しください。"
    }
  }

  var errorDescription: String? {
    switch self {
    case .invalidURL: "BridgeのURLを確認してください。"
    case .insecureURL: "BridgeはHTTPSで接続してください。HTTPはlocalhostのテストだけに限定されます。"
    case .missingFingerprint: "Bridgeの証明書フィンガープリントを入力してください。"
    case .invalidCode: "8桁のペアリングコードを入力してください。"
    case .keychain: "接続用のトークンをiPhoneの安全な場所へ保存できませんでした。"
    case .invalidResponse: "Bridgeから正しい応答がありませんでした。"
    case .server(let message): message
    case .certificate: "Bridgeの証明書がペアリング時と一致しません。接続をやり直してください。"
    case .network(let code): Self.networkMessage(code)
    case .policyChanged: "共有設定が変更されたため、同期をやり直します。"
    }
  }
}
