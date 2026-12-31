import Foundation

/// Off until the person turns it on in Settings: it costs battery and heat,
/// which only a real iPhone and a real meeting can measure.
enum RecordingChunkTranscriptionFeature {
  static let defaultsKey = "memora.recording.transcribeWhileRecording.experimental"
  static var isEnabled: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }
}

/// Transcribes finalized 15-minute originals while a recording continues.
/// It is one serial worker, never touches the live-display transcript, and
/// falls back to post-stop transcription if resources or writer lag make the
/// background pass unsafe.
actor RecordingChunkTranscription {
  static let shared = RecordingChunkTranscription()
  private struct Session {
    var manifest: RecordingAudioManifest?
    var segments: [TranscriptSegment] = []
    var completedParts: Set<Int> = []
    var fallback = false
    var task: Task<Void, Never>?
  }
  private var sessions: [UUID: Session] = [:]

  func begin(recordingID: UUID, manifest: RecordingAudioManifest) {
    guard RecordingChunkTranscriptionFeature.isEnabled else {
      sessions.removeValue(forKey: recordingID)
      return
    }
    sessions[recordingID]?.task?.cancel()
    sessions[recordingID] = Session(manifest: manifest)
  }

  /// Enqueue one finalized original by index. Never interrupts the recorder;
  /// each part is transcribed in order by the single worker task.
  func enqueue(recordingID: UUID, partIndex: Int, fileURL: URL, offset: TimeInterval,
               collectionOffset: TimeInterval, manifest: RecordingAudioManifest) {
    guard RecordingChunkTranscriptionFeature.isEnabled, canContinue(recordingID: recordingID) else { return }
    var session = sessions[recordingID] ?? Session(manifest: manifest)
    guard !session.completedParts.contains(partIndex), !session.fallback else { return }
    session.manifest = manifest
    sessions[recordingID] = session
    let previous = session.task
    session.task = Task { [weak self] in
      _ = await previous?.value
      guard let self, !Task.isCancelled, await self.canContinue(recordingID: recordingID) else { return }
      let outcome = await TranscriptionService.transcribe(fileURL: fileURL, onDeviceOnly: true)
      guard !Task.isCancelled else { return }
      let local: [TranscriptSegment]
      switch outcome {
      case .segments(let segments): local = segments
      // A quiet quarter of an hour is a result, not a failure.
      case .nothingRecognized: local = []
      case .cancelled: return
      case .failed, .unavailable:
        await self.markFallback(recordingID: recordingID)
        return
      }
      let shifted = local.compactMap { segment -> TranscriptSegment? in
        guard segment.timestamp.isFinite else { return nil }
        var mapped = segment
        mapped.timestamp += offset
        mapped.endTime = segment.endTime.map { $0 + offset }
        mapped.recognitionEngine = "recording-chunk"
        return mapped
      }
      await self.store(shifted, partIndex: partIndex, recordingID: recordingID)
    }
  }

  /// Finishes any remaining finalized parts after the microphone stops. Returns
  /// nil when disabled, in fallback mode, or cancelled so the normal saved-audio
  /// transcription path handles the recording instead.
  func finish(recordingID: UUID, manifest: RecordingAudioManifest, directory: URL,
              storageSafe: Bool) async -> [TranscriptSegment]? {
    guard RecordingChunkTranscriptionFeature.isEnabled, storageSafe,
          var session = sessions[recordingID], !session.fallback else {
      sessions.removeValue(forKey: recordingID)
      return nil
    }
    session.manifest = manifest
    sessions[recordingID] = session
    await session.task?.value
    guard let latest = sessions[recordingID], !latest.fallback else {
      sessions.removeValue(forKey: recordingID)
      return nil
    }
    for (index, part) in manifest.parts.enumerated() where !latest.completedParts.contains(index) {
      guard canContinue(recordingID: recordingID),
            let url = MediaFiles.resolve(part.fileName)
              ?? Optional(directory.appendingPathComponent(part.fileName)) else {
        sessions.removeValue(forKey: recordingID)
        return nil
      }
      let offset = Double(part.frameOffset) / Double(manifest.sampleRate)
      let outcome = await TranscriptionService.transcribe(fileURL: url, onDeviceOnly: true)
      let local: [TranscriptSegment]
      switch outcome {
      case .segments(let segments): local = segments
      case .nothingRecognized: local = []
      case .cancelled, .failed, .unavailable:
        sessions.removeValue(forKey: recordingID)
        return nil
      }
      let shifted = local.map { segment -> TranscriptSegment in
        var mapped = segment
        mapped.timestamp += offset
        mapped.endTime = segment.endTime.map { $0 + offset }
        mapped.recognitionEngine = "recording-chunk"
        return mapped
      }
      store(shifted, partIndex: index, recordingID: recordingID)
    }
    guard let final = sessions[recordingID], !final.fallback else { return nil }
    sessions.removeValue(forKey: recordingID)
    return final.segments.sorted { $0.timestamp < $1.timestamp }
  }

  func cancel(recordingID: UUID) {
    sessions[recordingID]?.task?.cancel()
    sessions.removeValue(forKey: recordingID)
  }

  private func canContinue(recordingID: UUID) -> Bool {
    guard RecordingChunkTranscriptionFeature.isEnabled,
          let session = sessions[recordingID], !session.fallback,
          !ProcessInfo.processInfo.isLowPowerModeEnabled,
          ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else {
      markFallback(recordingID: recordingID)
      return false
    }
    let directory = MediaFiles.directory
    guard (try? SourceMediaStaging.availableBytes(directory)) ?? 0 >= SourceMediaStaging.minimumAvailableBytes else {
      markFallback(recordingID: recordingID)
      return false
    }
    return true
  }

  private func markFallback(recordingID: UUID) {
    sessions[recordingID]?.fallback = true
  }

  private func store(_ segments: [TranscriptSegment], partIndex: Int, recordingID: UUID) {
    guard var session = sessions[recordingID], !session.fallback else { return }
    session.segments.append(contentsOf: segments)
    session.completedParts.insert(partIndex)
    sessions[recordingID] = session
  }
}
