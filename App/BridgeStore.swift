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

struct BridgeAgentCapability: Codable, Hashable, Identifiable, Sendable {
  var id: String
  var name: String
  var available: Bool
  var reason: String?
  var models: [String]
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

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.connectionKey),
       let saved = try? JSONDecoder().decode(BridgeConnection.self, from: data) {
      connection = saved
      if let host = URL(string: saved.baseURL)?.host {
        BridgeTrustStore.shared.add(host: host, fingerprint: saved.fingerprint)
      }
      Task { await refresh() }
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
      if BridgeShareSettingsStore.shared.settings.pendingRemoval {
        if (try? await disableSharing(
          revision: BridgeShareSettingsStore.shared.settings.policyRevision,
          refreshAfter: false)) != nil {
          BridgeShareSettingsStore.shared.settings.pendingRemoval = false
        }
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
    lastError = nil
    isWorking = false
    UserDefaults.standard.removeObject(forKey: Self.connectionKey)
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
        "model": model,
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

  func syncMemory(_ snapshot: [String: Any]) async throws -> BridgeSnapshotResult {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL) else {
      throw BridgeError.server("Bridgeに接続してください。")
    }
    let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
    let items = snapshot["items"] as? [[String: Any]] ?? []
    let deletedIDs = snapshot["deletedIDs"] as? [String] ?? []
    let keepIDs = items.compactMap { $0["itemID"] as? String }
    var accepted = 0
    var deleted = 0
    var syncedAt = ISO8601DateFormatter().string(from: .now)
    let batches = mirrorBatches(items)
    if batches.isEmpty {
      var body = snapshot
      body["items"] = []
      body["deletedIDs"] = deletedIDs
      body["full"] = true
      body["keepIDs"] = keepIDs
      body["complete"] = true
      let result: BridgeSnapshotResult = try await client.send(
        path: "/v1/mirror/snapshot", method: "POST", token: token, body: body
      )
      accepted = result.accepted
      deleted = result.deleted
      syncedAt = result.syncedAt
    } else {
      for (index, batch) in batches.enumerated() {
        let isLast = index == batches.count - 1
        var body = snapshot
        body["items"] = batch
        body["deletedIDs"] = isLast ? deletedIDs : []
        body["full"] = isLast
        if isLast {
          body["keepIDs"] = keepIDs
          body["complete"] = true
        }
        let result: BridgeSnapshotResult = try await client.send(
          path: "/v1/mirror/snapshot", method: "POST", token: token, body: body
        )
        accepted += result.accepted
        deleted += result.deleted
        syncedAt = result.syncedAt
      }
    }
    await refresh()
    return BridgeSnapshotResult(accepted: accepted, deleted: deleted, syncedAt: syncedAt)
  }

  /// Keep each request below the Bridge's 2 MB body limit even when one
  /// transcript is long.
  private func mirrorBatches(_ items: [[String: Any]]) -> [[[String: Any]]] {
    var batches: [[[String: Any]]] = []
    var current: [[String: Any]] = []
    var bytes = 0
    for item in items {
      let size = (try? JSONSerialization.data(withJSONObject: item).count) ?? 1
      if !current.isEmpty && (current.count >= 350 || bytes + size > 1_500_000) {
        batches.append(current)
        current = []
        bytes = 0
      }
      current.append(item)
      bytes += size
    }
    if !current.isEmpty { batches.append(current) }
    return batches
  }

  func disableSharing(revision: Int, refreshAfter: Bool = true) async throws -> BridgeMirrorStatus {
    guard let connection, let token = KeychainStore.string(forKey: Self.tokenAccount),
          let base = URL(string: connection.baseURL) else {
      throw BridgeError.server("Bridgeに接続してください。")
    }
    let client = BridgeHTTPClient(baseURL: base, fingerprint: connection.fingerprint)
    let result: BridgeMirrorStatus = try await client.send(
      path: "/v1/mirror/disable", method: "POST", token: token, body: ["revision": revision]
    )
    if var current = capabilities {
      current.mirror = result
      capabilities = current
    }
    if refreshAfter { await refresh() }
    return result
  }

  func registeredLLM(agent: BridgeAgentCapability, model: String) -> RegisteredLLM? {
    guard let connection, let base = URL(string: connection.baseURL) else { return nil }
    let endpoint = base.appendingPathComponent("v1")
    let modelID = model == agent.id ? agent.id : "\(agent.id):\(model)"
    return RegisteredLLM(
      provider: .openAI,
      modelID: modelID,
      name: "Memora Bridge · \(agent.name)",
      endpoint: endpoint,
      credentialAccount: Self.tokenAccount,
      supportsToolCalling: false
    )
  }

  private func persist(_ value: BridgeConnection) {
    if let data = try? JSONEncoder().encode(value) {
      UserDefaults.standard.set(data, forKey: Self.connectionKey)
    }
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

  static func message(for error: Error) -> String {
    if let bridge = error as? BridgeError, let message = bridge.errorDescription {
      return message
    }
    if let urlError = error as? URLError {
      switch urlError.code {
      case .cannotConnectToHost, .cannotFindHost, .timedOut, .networkConnectionLost,
           .notConnectedToInternet, .dnsLookupFailed:
        return "Bridgeに接続できませんでした。MacでBridgeが起動しているか確認してください。"
      case .secureConnectionFailed, .serverCertificateUntrusted,
           .serverCertificateHasBadDate, .serverCertificateNotYetValid,
           .serverCertificateHasUnknownRoot:
        return "Bridgeの証明書を確認できませんでした。接続を解除して再ペアリングしてください。"
      default:
        break
      }
    }
    return "Bridgeとの通信に失敗しました。もう一度お試しください。"
  }

  var errorDescription: String? {
    switch self {
    case .invalidURL: "BridgeのURLを確認してください。"
    case .insecureURL: "BridgeはHTTPSで接続してください。HTTPはlocalhostのテストだけに限定されます。"
    case .missingFingerprint: "Bridgeの証明書フィンガープリントを入力してください。"
    case .invalidCode: "8桁のペアリングコードを入力してください。"
    case .keychain: "接続トークンをKeychainへ保存できませんでした。"
    case .invalidResponse: "Bridgeから正しい応答がありませんでした。"
    case .server(let message): message
    case .certificate: "Bridgeの証明書がペアリング時と一致しません。接続をやり直してください。"
    }
  }
}
