import Foundation

@main
struct BridgeJobRunnerChecks {
  private struct ServerProcess {
    var process: Process
    var port: Int
    var logURL: URL
  }

  @MainActor
  static func main() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("bridge-job-runner-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let localStore = LocalStore(fileURL: root.appendingPathComponent("jobs.sqlite"))
    try localStore.prepare()
    let jobStore = BridgeJobStore(store: localStore)
    let registry = BridgeCancellationRegistry()
    let previousStore = BridgeJobRunner.jobStoreOverride
    let previousRegistry = BridgeJobRunner.cancellationRegistryOverride
    let previousDeadline = BridgeJobRunner.jobDeadlineOverride
    BridgeJobRunner.jobStoreOverride = jobStore
    BridgeJobRunner.cancellationRegistryOverride = registry
    BridgeJobRunner.jobDeadlineOverride = nil
    defer {
      BridgeJobRunner.jobStoreOverride = previousStore
      BridgeJobRunner.cancellationRegistryOverride = previousRegistry
      BridgeJobRunner.jobDeadlineOverride = previousDeadline
    }

    let repoRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let serverScript = repoRoot.appendingPathComponent("tools/checks/fixtures/bridge-job-stream-server.py")

    func startServer(_ mode: String) throws -> ServerProcess {
      let stateDir = root.appendingPathComponent("server-" + UUID().uuidString)
      try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
      let process = Process()
      process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
      process.arguments = ["python3", serverScript.path, stateDir.path, mode]
      let pipe = Pipe()
      process.standardOutput = pipe
      process.standardError = FileHandle.nullDevice
      try process.run()
      var bytes = Data()
      let handle = pipe.fileHandleForReading
      while !bytes.contains(10) {
        guard let chunk = try handle.read(upToCount: 1), !chunk.isEmpty else { break }
        bytes.append(chunk)
      }
      let text = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
      guard let port = Int(text) else {
        preconditionFailure("fixture server port missing: \(text)")
      }
      return ServerProcess(process: process, port: port,
        logURL: stateDir.appendingPathComponent("requests.jsonl"))
    }
    func stopServer(_ server: ServerProcess) {
      if server.process.isRunning {
        server.process.terminate()
        server.process.waitUntilExit()
      }
    }
    func readLog(_ url: URL) -> String {
      (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
    func waitForLog(_ url: URL, containing token: String) async throws {
      let deadline = Date.now.addingTimeInterval(3)
      while Date.now < deadline {
        if readLog(url).contains(token) { return }
        try await Task.sleep(for: .milliseconds(20))
      }
      preconditionFailure("server did not record \(token): \(readLog(url))")
    }
    func selection(port: Int) -> LLMSelection {
      LLMSelection(provider: .openAI, modelID: "codex:fixture",
        endpoint: URL(string: "http://127.0.0.1:\(port)/v1"),
        credentialAccount: LLMSelection.bridgeCredentialAccount)
    }

    // Normal completed SSE still yields the answer and saves the job state.
    let completeServer = try startServer("complete")
    defer { stopServer(completeServer) }
    let completeOperation = "op-complete"
    let completeLLM = selection(port: completeServer.port)
    let completeMemory = BridgeJobRunner.requestKey(system: "system", user: "user",
      llm: completeLLM, operationID: completeOperation)
    let completeResult = await BridgeJobRunner.run(system: "system", user: "user",
      llm: completeLLM, key: "fixture-device-token-complete", operationID: completeOperation,
      authorize: { true })
    guard case .answer(let completeText) = completeResult else {
      preconditionFailure("complete stream failed: \(completeResult)")
    }
    precondition(completeText == "完成回答")
    precondition(jobStore.record(for: completeMemory)?.state == .completed)

    // Revoking permission mid-stream stops receiving, cancels the remote job
    // and never saves a completed result.
    let revokeServer = try startServer("text")
    defer { stopServer(revokeServer) }
    let revokeOperation = "op-revoke"
    let revokeLLM = selection(port: revokeServer.port)
    let revokeMemory = BridgeJobRunner.requestKey(system: "system", user: "user",
      llm: revokeLLM, operationID: revokeOperation)
    var allowed = true
    var received: [String] = []
    let revokeResult = await BridgeJobRunner.run(system: "system", user: "user",
      llm: revokeLLM, key: "fixture-device-token-revoke", operationID: revokeOperation,
      authorize: { allowed },
      onText: { text in
        received.append(text)
        allowed = false
      })
    guard case .failure(let revokeFailure) = revokeResult, revokeFailure == .contextChanged else {
      preconditionFailure("revoked stream returned \(revokeResult)")
    }
    precondition(received == ["部分回答"])
    try await waitForLog(revokeServer.logURL, containing: "\"DELETE\"")
    let revokeLog = readLog(revokeServer.logURL)
    precondition(revokeLog.contains("/v1/jobs/job-1"), revokeLog)
    precondition(jobStore.record(for: revokeMemory) == nil)
    precondition(jobStore.records().filter { $0.baseURL == revokeLLM.baseURL.absoluteString }
      .allSatisfy { $0.state != .completed })

    // The 17-minute deadline is enforced while the event stream is quiet.
    let deadlineServer = try startServer("status")
    defer { stopServer(deadlineServer) }
    let deadlineOperation = "op-deadline"
    let deadlineLLM = selection(port: deadlineServer.port)
    let deadlineMemory = BridgeJobRunner.requestKey(system: "system", user: "user",
      llm: deadlineLLM, operationID: deadlineOperation)
    BridgeJobRunner.jobDeadlineOverride = 0.8
    let started = Date.now
    let deadlineResult = await BridgeJobRunner.run(system: "system", user: "user",
      llm: deadlineLLM, key: "fixture-device-token-deadline", operationID: deadlineOperation,
      authorize: { true })
    BridgeJobRunner.jobDeadlineOverride = nil
    precondition(Date.now.timeIntervalSince(started) < 5)
    guard case .failure(let deadlineFailure) = deadlineResult, deadlineFailure == .timedOut else {
      preconditionFailure("deadline stream returned \(deadlineResult)")
    }
    try await waitForLog(deadlineServer.logURL, containing: "\"DELETE\"")
    precondition(readLog(deadlineServer.logURL).contains("/v1/jobs/job-1"))
    precondition(jobStore.record(for: deadlineMemory) == nil)

    print("BridgeJobRunnerChecks: PASS; stream completion, mid-stream revocation cancels remote job without saving result, seamless deadline cancels remote job during quiet stream")
  }
}
