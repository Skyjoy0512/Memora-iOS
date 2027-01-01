import AVFAudio
import CoreMedia
import Foundation
import Speech

/// Transcribes audio with the chosen engine and falls back when it cannot run
/// here (missing assets, unsupported locale, or an engine that is not wired yet).
enum TranscriptionService {
  /// Choose the vocabulary at dispatch, even when engine settings changed while queued.
  static func transcribe(fileURL: URL?, vocabulary: [String] = [], cloudVocabulary: [String] = [], onDeviceOnly: Bool = false,
                         locale: Locale? = nil, isPreparedChunk: Bool = false,
                         recordingManifest: RecordingAudioManifest? = nil, recordingDirectory: URL? = nil,
                         onProgress: @escaping @Sendable (TranscriptionProgress) -> Void = { _ in },
                         authorizeCloud: (@MainActor @Sendable () -> Bool)? = nil) async -> TranscriptionOutcome {
    let isSegmented = (recordingManifest?.parts.count ?? 0) > 1
    guard fileURL != nil || isSegmented else { return .unavailable }

    let defaults = UserDefaults.standard
    let engine = onDeviceOnly ? .automatic : TranscriptionEngine(
      rawValue: defaults.string(forKey: "memora.transcriptionEngine") ?? ""
    ) ?? .automatic
    let language = RecognitionLanguage(
      rawValue: defaults.string(forKey: "memora.transcriptionLanguage") ?? ""
    ) ?? .japanese
    let locale = locale ?? language.locale

    switch engine {
    case .speechAnalyzer, .automatic:
      if !isPreparedChunk {
        if isSegmented {
          guard let recordingManifest, let recordingDirectory else { return .unavailable }
          return await RecordedAudioTranscription.transcribe(.parts(recordingManifest, directory: recordingDirectory),
            locale: locale, vocabulary: vocabulary, onProgress: onProgress) { chunkURL in
              await transcribe(fileURL: chunkURL, vocabulary: vocabulary, onDeviceOnly: true,
                locale: locale, isPreparedChunk: true)
            }
        }
        guard let fileURL else { return .unavailable }
        return await RecordedAudioTranscription.transcribe(fileURL, locale: locale, vocabulary: vocabulary,
          onProgress: onProgress) { chunkURL in
          await transcribe(fileURL: chunkURL, vocabulary: vocabulary, onDeviceOnly: true,
            locale: locale, isPreparedChunk: true)
        }
      }
      guard let fileURL else { return .unavailable }
      if #available(iOS 26.0, *) {
        do {
          switch try await SpeechAnalyzerTranscriber.transcribe(
            fileURL: fileURL,
            locale: locale,
            vocabulary: vocabulary
          ) {
          case .segments(let segments):
            return .segments(segments)
          case .nothingRecognized:
            return .nothingRecognized
          case .cancelled:
            return .cancelled
          }
        } catch SpeechAnalyzerTranscriber.Failure.unsupported {
          return .unavailable
        } catch is CancellationError {
          return .cancelled
        } catch {
          return .failed("文字起こしができませんでした。音声は残っています。もう一度お試しください。")
        }
      }
      return .unavailable

    case .cloud:
      guard let authorizeCloud else { return .unavailable }
      let provider = CloudProvider(
        rawValue: defaults.string(forKey: "memora.transcriptionProvider") ?? ""
      ) ?? .openAI
      do {
        if isSegmented {
          guard let recordingManifest, let recordingDirectory else { return .unavailable }
          guard recordingManifest.parts.count <= 512 else {
            return .failed("分割数が多すぎるため、クラウド文字起こしを実行できません。端末内の文字起こしを選んでください。")
          }
          var combined: [TranscriptSegment] = []
          for part in recordingManifest.parts {
            try Task.checkCancellation()
            guard await authorizeCloud() else { return .failed(RecordAccessPolicy.refusal) }
            guard let url = MediaFiles.resolve(part.fileName)
                    ?? Optional(recordingDirectory.appendingPathComponent(part.fileName)),
                  FileManager.default.fileExists(atPath: url.path) else {
              return .failed("分割音声の一部が見つからないため、クラウド文字起こしを実行できません。")
            }
            let offset = Double(part.frameOffset) / Double(recordingManifest.sampleRate)
            let segments = try await CloudTranscriptionService.transcribe(
              fileURL: url, locale: locale, provider: provider,
              vocabulary: cloudVocabulary, authorize: authorizeCloud
            )
            for segment in segments {
              guard offset.isFinite, offset >= 0, segment.timestamp.isFinite else {
                throw SourceMediaFailure.invalidTranscript
              }
              var mapped = segment
              mapped.timestamp = segment.timestamp + offset
              mapped.endTime = segment.endTime.map { $0 + offset }
              combined.append(mapped)
            }
          }
          return combined.isEmpty ? .nothingRecognized : .segments(combined)
        }
        guard let fileURL else { return .unavailable }
        guard await authorizeCloud() else { return .failed(RecordAccessPolicy.refusal) }
        // gpt-transcribe cuts the original at its own pauses, so the silence
        // trimmer's compressed time line must not be applied on top of it.
        let usesChunkedOpenAI = provider == .openAI && OpenAITranscriptionModel.active == .gptTranscribe
        let stage: SourceMediaStageLease? = usesChunkedOpenAI ? nil : try? await SourceMediaStaging.shared.acquire()
        defer { stage?.remove() }
        let trim = if let stage {
          await VoiceActivityTrimmer.trimmedAudio(for: fileURL, directory: stage.directory)
        } else {
          nil as VoiceActivityTrim?
        }
        try Task.checkCancellation()
        let segments = try await CloudTranscriptionService.transcribe(
          fileURL: trim?.url ?? fileURL,
          locale: locale,
          provider: provider,
          vocabulary: cloudVocabulary,
          onProgress: onProgress,
          authorize: authorizeCloud
        )
        guard let timeline = trim?.timeline else { return .segments(segments) }
        let duration = timeline.duration
        return try .segments(segments.map { segment in
          // Providers can round the duration past the last encoded sample.
          guard segment.timestamp <= duration + 0.25,
                let timestamp = timeline.originalTime(for: min(segment.timestamp, duration)) else {
            throw SourceMediaFailure.invalidTranscript
          }
          var mapped = segment
          mapped.timestamp = timestamp
          if let end = segment.endTime {
            guard end <= duration + 0.25,
                  let mappedEnd = timeline.originalTime(for: min(end, duration), isEnd: true) else {
              throw SourceMediaFailure.invalidTranscript
            }
            mapped.endTime = max(mappedEnd, timestamp)
          }
          return mapped
        })
      } catch CloudTranscriptionService.Failure.missingKey {
        return .failed("クラウド文字起こしのAPIキーが設定されていません。設定から入力してください。")
      } catch CloudTranscriptionService.Failure.unsupported {
        return .failed("このAIサービスは文字起こしに対応していません。設定で別のAIサービスを選んでください。")
      } catch CloudTranscriptionService.Failure.empty {
        return .failed("話し声を聞き取れませんでした。音声を確認して、もう一度お試しください。")
      } catch CloudTranscriptionService.Failure.tooLarge(let limit) {
        return .failed("音声が大きすぎます（上限\(limit / (1024 * 1024))MB）。ファイルを分割してお試しください。")
      } catch CloudTranscriptionService.Failure.consentDenied {
        return .failed("送信をやめました。音声は送信していません。クラウド文字起こしを使うには、もう一度操作して送信先への同意を確認してください。")
      } catch is CancellationError {
        return .cancelled
      } catch {
        return .failed("クラウド文字起こしができませんでした。インターネット接続とAPIキーを確認して、もう一度お試しください。")
      }

    case .onDevice:
      // Whisper still needs a bundled model; nothing can run here yet.
      return .unavailable
    }
  }
}

/// Apple's on-device `SpeechAnalyzer`, available from iOS 26.
@available(iOS 26.0, *)
private enum SpeechAnalyzerTranscriber {
  /// What one run over a saved file produced.
  enum Outcome {
    case segments([TranscriptSegment])
    case nothingRecognized
    case cancelled
  }

  enum Failure: Error {
    /// No engine can run here (device, OS, or the language asked for).
    case unsupported
    /// The engine ran and failed.
    case failed(String)
  }

  static func transcribe(fileURL: URL, locale: Locale, vocabulary: [String]) async throws -> Outcome {
    let diagnostic = AudioProcessingDiagnostics.current
    diagnostic?.setEngine(.appleSpeech)
    let preparation = diagnostic?.begin(.modelPreparation)
    let interval = AudioProcessingDiagnostics.signposter.beginInterval("SavedAudioTranscription")
    defer { AudioProcessingDiagnostics.signposter.endInterval("SavedAudioTranscription", interval) }
    guard SpeechTranscriber.isAvailable,
          let supportedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
      throw Failure.unsupported
    }

    // Saved audio is transcribed once, so volatile progress is not asked for:
    // with no `volatileResults`, a phrase is only reported once it has settled
    // and cannot be withdrawn. `audioTimeRange` keeps each result's time.
    let transcriber = SpeechTranscriber(
      locale: supportedLocale,
      transcriptionOptions: [.etiquetteReplacements],
      // No `volatileResults`: a saved file is transcribed once, so only settled
      // results are wanted. `audioTimeRange` keeps each result's time.
      reportingOptions: [],
      attributeOptions: [.audioTimeRange]
    )
    try Task.checkCancellation()

    // Pull the model down once, then it is reused.
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
      try await request.downloadAndInstall()
    }
    try Task.checkCancellation()

    let audioFile = try AVAudioFile(forReading: fileURL)
    diagnostic?.end(preparation, outcome: .success)
    let recognition = diagnostic?.begin(.recognition, audioSeconds: Double(audioFile.length) / audioFile.processingFormat.sampleRate)
    var diagnosticOutcome: AudioDiagnosticReport.Outcome = .failed
    defer { diagnostic?.end(recognition, outcome: Task.isCancelled ? .cancelled : diagnosticOutcome) }
    let analyzer = SpeechAnalyzer(modules: [transcriber])
    if !vocabulary.isEmpty {
      // Names and terms the recogniser would otherwise not know.
      let context = AnalysisContext()
      context.contextualStrings[.general] = vocabulary
      try? await analyzer.setContext(context)
    }

    // Lines are appended as they settle. Nothing accumulates the raw results, so
    // a long recording does not hold every progress string it ever produced.
    let collect = Task { () -> [TranscriptSegment] in
      var segments: [TranscriptSegment] = []
      for try await result in transcriber.results {
        let update = SpeechTranscriptionUpdate(
          text: String(result.text.characters),
          timestamp: CMTimeGetSeconds(result.range.start),
          isFinal: result.isFinal,
          endTime: CMTimeGetSeconds(CMTimeRangeGetEnd(result.range))
        )
        if let segment = SpeechTranscriptionSegments.segment(from: update) {
          segments.append(segment)
        }
      }
      return segments
    }
    // Whatever happens below — the parent being cancelled, an engine failure, or
    // a return — the collector does not outlive this call.
    defer { collect.cancel() }

    do {
      _ = try await analyzer.analyzeSequence(from: audioFile)
      try await analyzer.finalizeAndFinishThroughEndOfInput()
    } catch {
      // End the analysis session as well as the collector, so a cancelled or
      // failed run leaves no session behind.
      await analyzer.cancelAndFinishNow()
      if error is CancellationError { throw CancellationError() }
      throw Failure.failed("\(error)")
    }

    let segments: [TranscriptSegment]
    do {
      segments = try await collect.value
    } catch is CancellationError {
      await analyzer.cancelAndFinishNow()
      return .cancelled
    } catch {
      await analyzer.cancelAndFinishNow()
      throw Failure.failed("\(error)")
    }
    // The parent may have been cancelled while the results were being gathered.
    if Task.isCancelled {
      await analyzer.cancelAndFinishNow()
      return .cancelled
    }
    diagnosticOutcome = segments.isEmpty ? .empty : .success
    return segments.isEmpty ? .nothingRecognized : .segments(segments)
  }

}
