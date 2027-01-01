import Foundation
import AVFoundation

/// Transcribes a recording with a provider's API using the person's own key.
enum CloudTranscriptionService {
  enum Failure: Error {
    case missingKey
    case unsupported
    case http
    case empty
    /// The file is larger than the provider accepts, in bytes.
    case tooLarge(Int)
    /// The person did not agree to send audio to this company.
    case consentDenied
  }

  /// Upload limits from the providers' documentation. OpenAI's audio
  /// transcriptions endpoint accepts 25 MB; Deepgram's pre-recorded endpoint
  /// accepts up to 2 GB per request. Files are checked before anything is sent,
  /// so an oversized recording is explained rather than failing mid-upload.
  private static let openAILimit = 25 * 1024 * 1024
  private static let deepgramLimit = 2 * 1024 * 1024 * 1024
  private static let session = CloudHTTPTransport.hardenedSession(timeoutInterval: 600)

  static func transcribe(
    fileURL: URL,
    locale: Locale,
    provider: CloudProvider,
    vocabulary: [String] = [],
    onProgress: @escaping @Sendable (TranscriptionProgress) -> Void = { _ in },
    authorize: @escaping @MainActor @Sendable () -> Bool
  ) async throws -> [TranscriptSegment] {
    try await AudioProcessingDiagnostics.trace(.cloudTranscription) {
      try await perform(fileURL: fileURL, locale: locale, provider: provider, vocabulary: vocabulary,
                        onProgress: onProgress, authorize: authorize)
    } outcome: { $0.isEmpty ? .empty : .success }
  }

  private static func perform(fileURL: URL, locale: Locale, provider: CloudProvider, vocabulary: [String],
                              onProgress: @escaping @Sendable (TranscriptionProgress) -> Void,
                              authorize: @escaping @MainActor @Sendable () -> Bool) async throws -> [TranscriptSegment] {
    if let diagnostic = AudioProcessingDiagnostics.current,
       let duration = try? await AVURLAsset(url: fileURL).load(.duration).seconds {
      diagnostic.setAudioSeconds(duration)
    }
    guard let key = KeychainStore.string(forKey: "transcription.\(provider.rawValue)"), !key.isEmpty else {
      throw Failure.missingKey
    }
    guard await CloudAIConsentGate.ensureConsent(
      entry: .transcription,
      company: .transcription(provider),
      content: .audioTranscription
    ) else {
      throw Failure.consentDenied
    }

    let language = locale.language.languageCode?.identifier ?? "ja"

    let segments: [TranscriptSegment]
    switch provider {
    case .openAI:
      AudioProcessingDiagnostics.current?.setEngine(.openAIWhisper)
      switch OpenAITranscriptionModel.active {
      case .whisper1:
        segments = try await openAI(fileURL: fileURL, language: language, key: key, vocabulary: vocabulary, authorize: authorize)
      case .gptTranscribe:
        segments = try await openAIGPTTranscribe(fileURL: fileURL, language: language, key: key,
          vocabulary: vocabulary, onProgress: onProgress, authorize: authorize)
      }
    case .deepgram:
      AudioProcessingDiagnostics.current?.setEngine(.deepgramNova3)
      segments = try await deepgram(fileURL: fileURL, language: language, key: key, vocabulary: vocabulary, authorize: authorize)
    case .anthropic, .google:
      throw Failure.unsupported
    }

    try Task.checkCancellation()
    guard !segments.isEmpty else { throw Failure.empty }
    return segments
  }

  private static func openAI(fileURL: URL, language: String, key: String, vocabulary: [String],
                             authorize: @MainActor @Sendable () -> Bool) async throws -> [TranscriptSegment] {
    try checkSize(fileURL, limit: openAILimit)

    let boundary = "Boundary-\(UUID().uuidString)"
    let mime = MediaFiles.mimeType(for: fileURL)

    // The multipart body is assembled in a temporary file: a long recording is
    // never read into memory.
    let bodyURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("openai-upload-\(UUID().uuidString).body")
    defer { try? FileManager.default.removeItem(at: bodyURL) }

    guard FileManager.default.createFile(atPath: bodyURL.path, contents: nil,
      attributes: [.posixPermissions: 0o600]) else {
      throw Failure.unsupported
    }
    let body = try FileHandle(forWritingTo: bodyURL)
    defer { try? body.close() }

    func write(_ string: String) {
      body.write(Data(string.utf8))
    }
    func copyFileContents() throws {
      let input = try FileHandle(forReadingFrom: fileURL)
      defer { try? input.close() }
      while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
        try Task.checkCancellation()
        try body.write(contentsOf: chunk)
      }
    }

    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"model\"\r\n\r\n")
    write(OpenAITranscriptionModel.whisper1.rawValue + "\r\n")
    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"response_format\"\r\n\r\n")
    write("verbose_json\r\n")
    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"timestamp_granularities[]\"\r\n\r\n")
    write("segment\r\n")
    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"language\"\r\n\r\n")
    write("\(language)\r\n")
    if !vocabulary.isEmpty {
      // Whisper follows the spelling of words that appear in its prompt.
      write("--\(boundary)\r\n")
      write("Content-Disposition: form-data; name=\"prompt\"\r\n\r\n")
      write("用語: \(vocabulary.joined(separator: "、"))\r\n")
    }
    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"file\"; filename=\"audio.\(fileURL.pathExtension)\"\r\n")
    write("Content-Type: \(mime)\r\n\r\n")
    try copyFileContents()
    write("\r\n--\(boundary)--\r\n")
    try body.close()

    var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
    request.httpMethod = "POST"
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

    try Task.checkCancellation()
    guard await authorize() else { throw CancellationError() }
    let diagnostic = AudioProcessingDiagnostics.current
    let upload = diagnostic?.begin(.upload, audioSeconds: diagnostic?.snapshot.audioSeconds)
    let (data, response) = try await session.upload(for: request, fromFile: bodyURL)
    try CloudHTTPTransport.rejectRefusedRedirect(response)
    try validate(response)
    diagnostic?.end(upload, outcome: .success)
    let decode = diagnostic?.begin(.decode)
    let segments = try CloudTranscriptDecoder.openAI(data, language: language)
    diagnostic?.end(decode, outcome: .success)
    return segments
  }

  /// `gpt-transcribe` has no segment times. The recording is cut at pauses into
  /// pieces of at most 20 seconds, up to three are sent at once, a busy server
  /// is asked again, and one failure fails the whole transcription so no partial text is
  /// saved. Consent and the record's cloud permission are checked per upload.
  private static func openAIGPTTranscribe(
    fileURL: URL, language: String, key: String, vocabulary: [String],
    onProgress: @escaping @Sendable (TranscriptionProgress) -> Void,
    authorize: @escaping @MainActor @Sendable () -> Bool
  ) async throws -> [TranscriptSegment] {
    let asset = AVURLAsset(url: fileURL)
    let duration = try await asset.load(.duration).seconds
    guard duration.isFinite, duration > 0, duration <= VoiceActivityTimeline.maximumDuration else {
      throw Failure.unsupported
    }
    let timeline = try await voiceTimeline(for: fileURL, duration: duration)
    let levels = (try? await loudness(of: fileURL)) ?? []
    try Task.checkCancellation()
    let chunks = CloudTranscriptionChunkPlan.spoken(
      CloudTranscriptionChunkPlan.plan(levels: levels, duration: duration), in: timeline)
    guard !chunks.isEmpty else { throw Failure.empty }
    let keywords = CloudTranscriptionChunkPlan.keywords(vocabulary)
    let stage = try await SourceMediaStaging.shared.acquire()
    defer { stage.remove() }

    return try await withThrowingTaskGroup(of: (Int, [TranscriptSegment]).self) { group in
      var waiting = chunks.enumerated().makeIterator()
      var running = 0
      var collected: [Int: [TranscriptSegment]] = [:]
      var settled = 0
      var lines: [TranscriptSegment] = []
      while true {
        while running < 3, let (index, chunk) = waiting.next() {
          running += 1
          group.addTask {
            let chunkURL = stage.directory.appendingPathComponent("gpt-\(index).m4a")
            defer { try? FileManager.default.removeItem(at: chunkURL) }
            let chunkAsset = AVURLAsset(url: fileURL)
            guard let export = SourceMediaAudioExport(asset: chunkAsset,
              temporaryDirectory: stage.directory, chunk: chunk) else {
              throw Failure.unsupported
            }
            try await export.write(to: chunkURL, stageDirectory: stage.directory)
            try Task.checkCancellation()
            let decoded = try await uploadGPTChunk(chunkURL: chunkURL, key: key, language: language,
              keywords: keywords, start: chunk.start, end: chunk.start + chunk.duration,
              authorize: authorize)
            return (index, decoded)
          }
        }
        guard let result = try await group.next() else { break }
        running -= 1
        collected[result.0] = result.1
        // Only the unbroken beginning counts as done, so the minutes shown are true.
        while let next = collected[settled] {
          lines += next
          onProgress(.init(heard: chunks[settled].start + chunks[settled].duration, total: duration, lines: lines))
          settled += 1
        }
      }
      return lines
    }
  }

  /// Loudness every 50 ms, read in small buffers so a long recording stays on disk.
  private static func loudness(of url: URL) async throws -> [Float] {
    try await Task.detached(priority: .userInitiated) {
      let file = try AVAudioFile(forReading: url)
      let format = file.processingFormat
      let frames = AVAudioFrameCount(format.sampleRate * CloudTranscriptionChunkPlan.levelStep)
      guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return [] }
      var levels: [Float] = []
      while file.framePosition < file.length {
        try Task.checkCancellation()
        try file.read(into: buffer, frameCount: frames)
        guard buffer.frameLength > 0, let samples = buffer.floatChannelData?[0] else { break }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        levels.append(10 * log10(max(sum / Float(buffer.frameLength), 1e-10)))
      }
      return levels
    }.value
  }

  private static func voiceTimeline(for fileURL: URL, duration: TimeInterval) async throws -> VoiceActivityTimeline {
    do {
      if let timeline = try await VoiceActivityModelAssets.shared.withModel({ model in
        try await FluidVoiceActivityEvaluator(model: model).evaluate(fileURL)
      }), !timeline.ranges.isEmpty {
        return timeline
      }
    } catch is CancellationError {
      throw CancellationError()
    } catch { }
    return VoiceActivityTimeline(ranges: [.init(start: 0, duration: duration)])
  }

  private static func uploadGPTChunk(
    chunkURL: URL, key: String, language: String, keywords: [String],
    start: TimeInterval, end: TimeInterval,
    authorize: @escaping @MainActor @Sendable () -> Bool
  ) async throws -> [TranscriptSegment] {
    try checkSize(chunkURL, limit: openAILimit)
    guard await CloudAIConsentGate.ensureConsent(
      entry: .transcription,
      company: .transcription(.openAI),
      content: .audioTranscription
    ) else {
      throw Failure.consentDenied
    }
    let boundary = "Boundary-\(UUID().uuidString)"
    let bodyURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("openai-gpt-upload-\(UUID().uuidString).body")
    defer { try? FileManager.default.removeItem(at: bodyURL) }
    guard FileManager.default.createFile(atPath: bodyURL.path, contents: nil,
      attributes: [.posixPermissions: 0o600]) else {
      throw Failure.unsupported
    }
    let body = try FileHandle(forWritingTo: bodyURL)
    defer { try? body.close() }
    func write(_ string: String) { body.write(Data(string.utf8)) }
    func field(_ name: String, _ value: String) {
      write("--\(boundary)\r\n")
      write("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
      write("\(value)\r\n")
    }
    field("model", OpenAITranscriptionModel.gptTranscribe.rawValue)
    field("response_format", "json")
    field("languages[]", language)
    for keyword in keywords { field("keywords[]", keyword) }
    write("--\(boundary)\r\n")
    write("Content-Disposition: form-data; name=\"file\"; filename=\"audio.\(chunkURL.pathExtension)\"\r\n")
    write("Content-Type: \(MediaFiles.mimeType(for: chunkURL))\r\n\r\n")
    let input = try FileHandle(forReadingFrom: chunkURL)
    defer { try? input.close() }
    while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
      try Task.checkCancellation()
      try body.write(contentsOf: chunk)
    }
    write("\r\n--\(boundary)--\r\n")
    try body.close()

    var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
    request.httpMethod = "POST"
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    for attempt in 0... {
      try Task.checkCancellation()
      // Asked again before every try: the permission may have gone meanwhile.
      guard await authorize() else { throw CancellationError() }
      do {
        let (data, response) = try await session.upload(for: request, fromFile: bodyURL)
        try CloudHTTPTransport.rejectRefusedRedirect(response)
        if let http = response as? HTTPURLResponse,
           let delay = CloudTranscriptionChunkPlan.retryDelay(status: http.statusCode,
             retryAfter: http.value(forHTTPHeaderField: "Retry-After"), attempt: attempt) {
          try await Task.sleep(for: .seconds(delay))
          continue
        }
        try validate(response)
        return try CloudTranscriptDecoder.gptTranscribe(data, language: language, start: start, end: end)
      } catch let error as URLError where error.code != .cancelled {
        guard let delay = CloudTranscriptionChunkPlan.retryDelay(status: 503, retryAfter: nil, attempt: attempt) else {
          throw error
        }
        try await Task.sleep(for: .seconds(delay))
      }
    }
    throw Failure.http
  }

  private static func deepgram(fileURL: URL, language: String, key: String, vocabulary: [String],
                               authorize: @MainActor @Sendable () -> Bool) async throws -> [TranscriptSegment] {
    try checkSize(fileURL, limit: deepgramLimit)

    var components = URLComponents(string: "https://api.deepgram.com/v1/listen")
    components?.queryItems = [
      URLQueryItem(name: "model", value: "nova-3"),
      URLQueryItem(name: "language", value: language),
      URLQueryItem(name: "punctuate", value: "true"),
      URLQueryItem(name: "utterances", value: "true"),
      URLQueryItem(name: "mip_opt_out", value: "true")
    ] + vocabulary.prefix(50).map { URLQueryItem(name: "keyterm", value: $0) }

    guard let url = components?.url else { throw Failure.unsupported }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Token \(key)", forHTTPHeaderField: "Authorization")
    request.setValue(MediaFiles.mimeType(for: fileURL), forHTTPHeaderField: "Content-Type")

    try Task.checkCancellation()
    guard await authorize() else { throw CancellationError() }
    let diagnostic = AudioProcessingDiagnostics.current
    let upload = diagnostic?.begin(.upload, audioSeconds: diagnostic?.snapshot.audioSeconds)
    let (data, response) = try await session.upload(for: request, fromFile: fileURL)
    try CloudHTTPTransport.rejectRefusedRedirect(response)
    try validate(response)
    diagnostic?.end(upload, outcome: .success)
    let decode = diagnostic?.begin(.decode)
    let segments = try CloudTranscriptDecoder.deepgram(data, language: language)
    diagnostic?.end(decode, outcome: .success)
    return segments
  }

  /// Refuses a file that is too large before any of it is sent.
  private static func checkSize(_ fileURL: URL, limit: Int) throws {
    guard let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
      throw Failure.unsupported
    }
    guard size <= limit else {
      throw Failure.tooLarge(limit)
    }
  }

  private static func validate(_ response: URLResponse) throws {
    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
      throw Failure.http
    }
  }
}
