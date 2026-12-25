import Foundation

/// Reproduces summary planning for a synthetic one-hour Japanese transcript
/// without contacting any AI. It uses the measured OpenCode v2.6.5 limits
/// fixture and reports how the old full-output reservation compares with the
/// summary-bounded reservation.
@main enum BridgeSummaryBudgetChecks {
  private struct Model: Decodable {
    var id: String
    var providerID: String
    var limit: Limit
  }
  private struct Limit: Decodable {
    var context: Int?
    var input: Int?
    var output: Int?
  }
  private struct Fixture: Decodable {
    var data: [Model]
  }

  static func main() {
    let fixturePath = "bridge/test/fixtures/opencode-models-v2.6.5.json"
    guard let fixtureData = try? Data(contentsOf: URL(fileURLWithPath: fixturePath)),
          let fixture = try? JSONDecoder().decode(Fixture.self, from: fixtureData),
          fixture.data.count == 39,
          let measured = fixture.data.first(where: {
            $0.providerID == "opencode-go" && $0.id == "deepseek-v4.1-flash"
          }),
          let rawContext = measured.limit.context, rawContext > 0,
          let output = measured.limit.output, output > 0 else {
      preconditionFailure("measured OpenCode fixture missing")
    }
    let context = measured.limit.input.map { min(rawContext, $0) } ?? rawContext
    precondition(context == 1_000_000 && output == 384_000)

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

    let llm = LLMSelection(provider: .openAI, modelID: "opencode:opencode-go/deepseek-v4.1-flash",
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

    let reported = ModelReportedLimit(contextTokens: context, maxOutputTokens: output,
      maxRequestBytes: 96_000, maxConcurrency: 1, source: "opencode-cli",
      note: "OpenCode CLIが報告した上限です。")
    ModelCapabilityRegistry.updateReportedLimits(["\(llm.provider.rawValue):\(llm.modelID)": reported])
    let bridgeCapabilities = ModelCapabilityRegistry.capabilities(for: llm)
    precondition(bridgeCapabilities.source == .bridgeReported)
    precondition(bridgeCapabilities.contextWindowTokens == context)
    precondition(bridgeCapabilities.maximumOutputTokens == output)
    precondition(bridgeCapabilities.maximumRequestBytes == 96_000)
    let beforeReservation = max(1_024, min(bridgeCapabilities.maximumOutputTokens, 128_000))
    let afterReservation = ModelCapabilityRegistry.outputReservation(for: llm)
    precondition(beforeReservation == 128_000 && afterReservation == 16_384)
    let beforeBudget = SummaryTokenBudget(capabilities: bridgeCapabilities,
      outputReservation: beforeReservation, instructionText: instructionText)!
    let afterBudget = SummaryTokenBudget(capabilities: bridgeCapabilities,
      outputReservation: afterReservation, instructionText: instructionText)!
    guard case .success(let beforeParts) = SummaryInputPartition.make(units, capacity: beforeBudget.sourceCapacity),
          case .success(let afterParts) = SummaryInputPartition.make(units, capacity: afterBudget.sourceCapacity) else {
      preconditionFailure("measured plan failed")
    }
    precondition(afterParts.count <= beforeParts.count)
    precondition(afterBudget.sourceCapacity >= beforeBudget.sourceCapacity)

    // The 96,000-byte request cap must fit the Bridge prompt wrapper too.
    let preambleBytes = 702
    let wrapperBytes = preambleBytes + 32
    precondition(instructionText.utf8.count + afterBudget.sourceCapacity + wrapperBytes <= 96_000,
      "budget leaves no room for Bridge framing")
    precondition(conservativeParts.count > afterParts.count, "measured limits should reduce splitting")
    precondition(afterParts.count == 1, "measured limits should fit the one-hour transcript in one part")

    // Manual override still wins over the measured Bridge-reported values.
    let overrideKey = ModelCapabilityOverrides.key(provider: llm.provider, modelID: llm.modelID)
    let overridden = ModelCapabilities.resolve(provider: llm.provider, modelID: llm.modelID,
      hasCustomEndpoint: true,
      overrides: [overrideKey: ModelCapabilityOverride(contextWindowTokens: 64_000,
        maximumOutputTokens: 8_000, maximumRequestBytes: nil)],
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
    print("BridgeSummaryBudgetChecks: PASS; transcript \(characters) chars / \(instructionText.utf8.count) instruction bytes; measured OpenCode context \(context) output \(output); splits conservative \(conservativeParts.count) → before \(beforeParts.count) → after \(afterParts.count); reservation \(beforeReservation) → \(afterReservation); capacity \(conservativeBudget.sourceCapacity) → \(beforeBudget.sourceCapacity) → \(afterBudget.sourceCapacity) bytes; manual override preserved")
  }
}
