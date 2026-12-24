import Foundation

/// Reproduces summary planning for a synthetic one-hour Japanese transcript
/// without contacting any AI. It reports how many parts the conservative
/// profile needs versus the limits reported by OpenCode through the Bridge.
@main enum BridgeSummaryBudgetChecks {
  static func main() {
    let segmentText = String(repeating: "本日の会議では来週の予定と担当を確認し、予算の条件と例外を整理しました。", count: 2)
    precondition(segmentText.count == 72)
    var transcript: [TranscriptSegment] = []
    for index in 0..<250 {
      let speaker = index % 2 == 0 ? "佐藤" : "鈴木"
      transcript.append(TranscriptSegment(
        id: SummarySourceSegmentID.make(sourceID: UUID(), index: index),
        speaker: speaker, speakerIsCertain: true,
        timestamp: Double(index) * 14.4, text: segmentText,
        endTime: Double(index) * 14.4 + 13))
    }
    let characters = transcript.reduce(0) { $0 + $1.text.count }
    precondition(characters == 18_000, "synthetic transcript must be about 18,000 characters")
    let input = MeetingSummaryInput(title: "一時間の定例会議", date: .now, duration: 3_600,
      participantNames: ["佐藤", "鈴木"], transcript: transcript,
      template: .builtIn(.meetingMinutes))
    let sourceIndex = SummarySourceIndex(transcript)
    let units = sourceIndex.units(hasTimestamps: true, compact: true)
    let legend = sourceIndex.legend
    let instructions = [SummaryPrompt.document(for: input, transcript: ""),
      SummaryPrompt.partNotes(for: input, part: 512, of: 512, range: "999:59〜999:59", transcript: ""),
      SummaryPrompt.intermediateMerge(for: input, notes: ""), SummaryPrompt.merge(for: input, notes: "")]
      .max { $0.utf8.count < $1.utf8.count } ?? ""
    let instructionText = SummaryPrompt.system + instructions + legend

    let llm = LLMSelection(provider: .openAI, modelID: "opencode:provider/model",
      endpoint: URL(string: "https://bridge.local/v1"), credentialAccount: LLMSelection.bridgeCredentialAccount)
    ModelCapabilityRegistry.updateReportedLimits([:])
    let conservativeCapabilities = ModelCapabilityRegistry.capabilities(for: llm)
    precondition(conservativeCapabilities.source == .conservative)
    let conservativeBudget = SummaryTokenBudget(capabilities: conservativeCapabilities,
      outputReservation: ModelCapabilityRegistry.outputReservation(for: llm),
      instructionText: instructionText)!
    guard case .success(let conservativeParts) = SummaryInputPartition.make(units, capacity: conservativeBudget.sourceCapacity) else {
      preconditionFailure("conservative plan failed")
    }

    let reported = ModelReportedLimit(contextTokens: 128_000, maxOutputTokens: 8_000,
      maxRequestBytes: 96_000, maxConcurrency: 1, source: "opencode-cli",
      note: "OpenCode CLIが報告した上限です。")
    ModelCapabilityRegistry.updateReportedLimits(["\(llm.provider.rawValue):\(llm.modelID)": reported])
    let bridgeCapabilities = ModelCapabilityRegistry.capabilities(for: llm)
    precondition(bridgeCapabilities.source == .bridgeReported)
    precondition(bridgeCapabilities.contextWindowTokens == 128_000)
    precondition(bridgeCapabilities.maximumOutputTokens == 8_000)
    precondition(bridgeCapabilities.maximumRequestBytes == 96_000)
    let bridgeBudget = SummaryTokenBudget(capabilities: bridgeCapabilities,
      outputReservation: ModelCapabilityRegistry.outputReservation(for: llm),
      instructionText: instructionText)!
    guard case .success(let bridgeParts) = SummaryInputPartition.make(units, capacity: bridgeBudget.sourceCapacity) else {
      preconditionFailure("reported plan failed")
    }

    // The 96,000-byte request cap must fit the Bridge prompt wrapper too.
    let preambleBytes = 702
    let wrapperBytes = preambleBytes + 32
    precondition(instructionText.utf8.count + bridgeBudget.sourceCapacity + wrapperBytes <= 96_000,
      "budget leaves no room for Bridge framing")
    precondition(conservativeParts.count > bridgeParts.count, "reported limits should reduce splitting")
    precondition(bridgeParts.count == 1, "reported limits should fit the one-hour transcript in one part")

    // Manual override still wins over the Bridge-reported values.
    let overrideKey = ModelCapabilityOverrides.key(provider: llm.provider, modelID: llm.modelID)
    let overridden = ModelCapabilities.resolve(provider: llm.provider, modelID: llm.modelID,
      hasCustomEndpoint: true,
      overrides: [overrideKey: ModelCapabilityOverride(contextWindowTokens: 64_000, maximumOutputTokens: nil, maximumRequestBytes: nil)],
      reported: reported)
    precondition(overridden.contextWindowTokens == 64_000 && overridden.source == .userOverride)
    precondition(overridden.maximumOutputTokens == 8_000)

    // Codex/Claude report no core limits: they keep conservative planning and
    // show 「上限が未確認」 instead of borrowing another model's numbers.
    let unverified = ModelReportedLimit(contextTokens: nil, maxOutputTokens: nil,
      maxRequestBytes: nil, maxConcurrency: 1, source: "unverified", note: "Codexの上限は未確認です。")
    precondition(unverified.displayText.contains("上限が未確認"))
    precondition(ModelReportedLimit(contextTokens: nil, maxOutputTokens: nil,
      maxRequestBytes: nil, maxConcurrency: nil, source: nil, note: nil).displayText == "上限が未確認")
    let codexLLM = LLMSelection(provider: .openAI, modelID: "codex:codex",
      endpoint: URL(string: "https://bridge.local/v1"), credentialAccount: LLMSelection.bridgeCredentialAccount)
    ModelCapabilityRegistry.updateReportedLimits(["\(codexLLM.provider.rawValue):\(codexLLM.modelID)": unverified])
    let codexCapabilities = ModelCapabilityRegistry.capabilities(for: codexLLM, overrides: [:])
    precondition(codexCapabilities.source == .conservative)
    precondition(codexCapabilities.contextWindowTokens == 32_768 && codexCapabilities.maximumOutputTokens == 8_192)
    // OpenCode fallback still carries the 96,000-byte Bridge request cap while
    // leaving context/output unknown (conservative planning).
    let fallback = ModelReportedLimit(contextTokens: nil, maxOutputTokens: nil,
      maxRequestBytes: 96_000, maxConcurrency: 1, source: "bridge-code", note: "OpenCodeの上限は未確認です。")
    ModelCapabilityRegistry.updateReportedLimits(["\(llm.provider.rawValue):\(llm.modelID)": fallback])
    let fallbackCapabilities = ModelCapabilityRegistry.capabilities(for: llm, overrides: [:])
    precondition(fallbackCapabilities.source == .conservative)
    precondition(fallbackCapabilities.maximumRequestBytes == 96_000)
    precondition(fallbackCapabilities.contextWindowTokens == 32_768)

    ModelCapabilityRegistry.updateReportedLimits([:])
    print("BridgeSummaryBudgetChecks: PASS; transcript \(characters) chars / \(instructionText.utf8.count) instruction bytes; splits conservative \(conservativeParts.count) → OpenCode reported \(bridgeParts.count) (capacity \(conservativeBudget.sourceCapacity) → \(bridgeBudget.sourceCapacity) bytes); manual override preserved")
  }
}
