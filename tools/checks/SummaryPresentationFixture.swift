import Foundation

/// The parts of the pipeline this check never reaches: no request is sent.
@MainActor enum CloudAIService {
  static func completeStreaming(system: String, user: String, llm: LLMSelection,
    transport: CloudHTTPTransport? = nil, processingMode: SummaryProcessingMode = .balanced,
    operationID: String? = nil, authorize: (@MainActor () -> Bool)? = nil,
    onActivity: (@MainActor () -> Void)? = nil, onText: (@MainActor (String) -> Void)? = nil,
    onProgress: @escaping @MainActor (Int) -> Void) async -> AIAnswerResult { .failure(.noEngine) }
}
enum AIEngineService { static func effectiveEngine(_ engine: AIEngine) -> AIEngine { engine } }
enum OnDeviceSummarizer {
  static func summarize(_ input: MeetingSummaryInput, progress: @escaping @MainActor (String) -> Void) async -> Result<MeetingSummary, AIAnswerFailure> { .failure(.noEngine) }
}
enum MediaFiles {
  static func reference(for url: URL) -> String? { url.path }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
  static func resolve(_ reference: String) -> URL? { URL(fileURLWithPath: reference) }
}
