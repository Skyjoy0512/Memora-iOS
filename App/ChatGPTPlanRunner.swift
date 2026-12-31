import Foundation

/// Writes an answer with the person's own ChatGPT plan.
enum ChatGPTPlanRunner {
  static func run(system: String, user: String, llm: LLMSelection,
                  sessionConfiguration: URLSessionConfiguration = .ephemeral,
                  admission: SummaryRequestAdmission = .shared,
                  authorize: (@MainActor () -> Bool)? = nil,
                  onActivity: (@MainActor () -> Void)? = nil,
                  onProgress: (@MainActor (Int) -> Void)? = nil,
                  onText: (@MainActor (String) -> Void)? = nil) async -> AIAnswerResult {
    do {
      let token = try await ChatGPTPlanAccess.accessToken()
      if let authorize, !(await authorize()) { throw AIAnswerFailure.cancelled }
      return .answer(try await stream(system: system, user: user, llm: llm, token: token,
        sessionConfiguration: sessionConfiguration, admission: admission, authorize: authorize,
        onActivity: onActivity, onProgress: onProgress, onText: onText))
    } catch let failure as AIAnswerFailure {
      return .failure(failure)
    } catch is CancellationError {
      return .failure(.cancelled)
    } catch let error as URLError {
      return .failure(CloudAIService.failure(for: error))
    } catch {
      return .failure(.network)
    }
  }

  private static func stream(system: String, user: String, llm: LLMSelection, token: String,
                             sessionConfiguration: URLSessionConfiguration, admission: SummaryRequestAdmission,
                             authorize: (@MainActor () -> Bool)?,
                             onActivity: (@MainActor () -> Void)?,
                             onProgress: (@MainActor (Int) -> Void)?,
                             onText: (@MainActor (String) -> Void)?) async throws -> String {
    var request = URLRequest(url: ChatGPTPlanProtocol.url)
    request.httpMethod = "POST"
    // The gap allowed between two pieces of the stream, not the whole answer.
    request.timeoutInterval = 300
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.httpBody = try ChatGPTPlanProtocol.body(system: system, user: user, modelID: llm.modelID)

    let transport = CloudHTTPTransport(endpoint: ChatGPTPlanProtocol.url, configuration: sessionConfiguration,
      summaryConcurrency: 1, admission: admission)
    defer { transport.invalidate() }
    let permit = try await transport.admit(request)
    do {
      try Task.checkCancellation()
      if let authorize, !(await authorize()) { throw AIAnswerFailure.contextChanged }
      let (bytes, response) = try await transport.bytes(for: request)
      await transport.observe(response, permit: permit)
      try CloudHTTPTransport.rejectRefusedRedirect(response)
      guard let http = response as? HTTPURLResponse else { throw AIAnswerFailure.network }
      guard (200..<300).contains(http.statusCode) else {
        throw ChatGPTPlanProtocol.failure(status: http.statusCode, body: try await errorBody(bytes))
      }
      let text = try await read(bytes, onActivity: onActivity, onProgress: onProgress, onText: onText)
      await transport.release(permit)
      return text
    } catch {
      await transport.release(permit)
      throw error
    }
  }

  @concurrent
  static func read<Bytes: AsyncSequence & Sendable>(
    _ bytes: Bytes,
    onActivity: (@MainActor () -> Void)? = nil,
    onProgress: (@MainActor (Int) -> Void)? = nil,
    onText: (@MainActor (String) -> Void)? = nil
  ) async throws -> String where Bytes.Element == UInt8 {
    var events = CloudSSEEventDecoder()
    events.maximumBytes = CloudStreamAccumulator.maximumSummaryWireBytes
    var reader = ChatGPTPlanProtocol.Reader()
    var published = 0
    var lastPublication = ContinuousClock.now
    for try await byte in bytes {
      try Task.checkCancellation()
      guard let payload = try events.consume(byte) else { continue }
      try reader.consume(payload)
      if reader.isFinished { break }
      let now = ContinuousClock.now
      guard published == 0 || lastPublication.duration(to: now) >= .milliseconds(100) else { continue }
      lastPublication = now
      await onActivity?()
      guard reader.text.utf8.count > published else { continue }
      published = reader.text.utf8.count
      await onText?(reader.text)
      await onProgress?(reader.text.count)
    }
    if !reader.isFinished, let payload = try events.finish() { try reader.consume(payload) }
    try Task.checkCancellation()
    let answer = try reader.answer()
    await onText?(answer)
    await onProgress?(answer.count)
    return answer
  }

  private static func errorBody<Bytes: AsyncSequence>(_ bytes: Bytes) async throws -> Data where Bytes.Element == UInt8 {
    var data = Data()
    for try await byte in bytes {
      guard data.count < 64 * 1_024 else { break }
      data.append(byte)
    }
    return data
  }
}
