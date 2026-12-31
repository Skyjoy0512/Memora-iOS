import Foundation

extension MemoraModel {
  /// Marks records whose processing was interrupted by a stop or a crash, so the
  /// screen shows a retry rather than a spinner.
  func recoverInterruptedJobs() {
    let ids = Set(processing.activeIDStrings.compactMap(UUID.init(uuidString:)))
    guard !ids.isEmpty else { return }
    // Older builds did not persist an attempt marker before sending. Treat
    // their interrupted requests conservatively rather than replaying them.
    var jobs = pendingSummaryJobs
    for index in jobs.indices where ids.contains(jobs[index].meetingID) {
      jobs[index].requiresUserRetry = true
    }
    if persistNow(jobs, forKey: StorageKey.pendingSummaryJobs) { pendingSummaryJobs = jobs }
    processing.restoreInterrupted([])
    persistInterruptedJobs()

    var changed = false
    for index in meetings.indices where ids.contains(meetings[index].id) {
      switch meetings[index].status {
      case .importing, .transcribing, .organizing:
        meetings[index].status = hasPendingSummary(meetings[index].id) && !meetings[index].transcript.isEmpty
          ? .waitingForSummary : .failed("処理が途中で止まりました。音声は残っています。もう一度お試しください。")
        changed = true
      default:
        break
      }
    }
    if changed {
      persistMeetings()
    }
  }

  func persistInterruptedJobs() {
    recoverCancelledSummaryRuns()
    persistInBackground(processing.activeIDStrings, forKey: StorageKey.activeJobs)
  }

  func retryProcessing(_ id: UUID) {
    guard updateMeeting(id, change: { meeting in
      meeting.status = .transcribing(0.08)
    }) else { return }
    beginProcessing(id)
  }

  /// Starts transcription for any record that has audio and is not already being
  /// processed: an imported file and a recovered recording take the same path.
  func startTranscription(_ id: UUID, onDeviceOnly: Bool = false, automaticallySummarize: Bool = false) {
    guard ProtectedDataGate.isAvailable else {
      lockedDeferredTranscriptionIDs.insert(id)
      lockedDeferredTranscriptionOptions[id] = (onDeviceOnly, automaticallySummarize)
      Task { [weak self] in
        await ProtectedDataGate.waitUntilAvailable()
        guard !Task.isCancelled else { return }
        await self?.resumeAfterProtectedDataAvailable()
      }
      return
    }
    guard let meeting = meeting(id: id),
          meeting.hasTranscriptionAudio,
          !processing.isActive(id), !speakerAnalysisIDs.contains(id), !isRestoring, isStoreWritable() else { return }
    guard updateMeeting(id, change: { $0.status = .transcribing(0.08) }) else { return }
    runTranscription(id, progress: 0.62, recordsTiming: false, onDeviceOnly: onDeviceOnly, automaticallySummarize: automaticallySummarize)
  }


  func beginProcessing(_ id: UUID) {
    // The save awaited stopContinuous and the writer manifest before this call;
    // runTranscription still awaits realtimeTranscriber.waitUntilStopped before
    // starting the saved-audio engine, so no fixed preparation sleep is needed.
    runTranscription(id, progress: 0.58, recordsTiming: true, preparingSince: Date())
  }

  /// The one transcription job both entry points share. They differ only in the
  /// progress position and whether the run counts toward the performance log.
  private func runTranscription(
    _ id: UUID,
    progress: Double,
    recordsTiming: Bool,
    onDeviceOnly: Bool = false,
    automaticallySummarize: Bool = false,
    preparingSince: Date? = nil
  ) {
    guard !isRestoring, isStoreWritable(), !speakerAnalysisIDs.contains(id),
          let original = meeting(id: id) else { return }
    beginProcessingLease(for: id)
    let revision = ProcessingService.inputRevision(original.transcript)
    let generation = aiWorkspaceGeneration
    let selectedEngine = onDeviceOnly ? TranscriptionEngine.speechAnalyzer : EngineAvailability.currentTranscriptionEngine()
    let selectedLanguage = EngineAvailability.currentTranscriptionLanguage()
    let selectedProvider = EngineAvailability.currentTranscriptionProvider()

    processing.run(id: id) { [weak self] in
      guard let self else { return TranscriptionOutcome.unavailable }
      guard self.currentTeamID == nil, self.aiWorkspaceGeneration == generation,
            self.meeting(id: id)?.privacy == original.privacy,
            self.meeting(id: id)?.hasSameAudioInput(as: original) == true else { return .cancelled }
      guard original.recordingAudioManifest?.isValid(for: id) ?? true else {
        return .failed(RecordingAudioValidation.manifestNotice)
      }
      if selectedEngine == .cloud, !RecordAccessPolicy.allows(original.effectivePrivacy, purpose: .cloudAI) {
        return .failed(RecordAccessPolicy.refusal)
      }
      // Wait for protected files and Keychain entries. While locked this job
      // must pause rather than report a false missing-key or missing-audio error.
      await ProtectedDataGate.waitUntilAvailable()
      guard !Task.isCancelled else { return .cancelled }
      // Checked before the job starts, so a missing key or an unsupported
      // language is reported at once instead of after a spinner.
      let availability = await EngineAvailability.transcription(
        selectedEngine,
        language: selectedLanguage,
        provider: selectedProvider
      )
      guard availability.isReady else {
        return .failed(availability.message ?? "文字起こしを開始できませんでした。")
      }
      let startedAt = Date()
      defer {
        if recordsTiming {
          self.performance.record(
            "処理（文字起こし）",
            milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000
          )
        }
      }
      guard !Task.isCancelled else { return .unavailable }
      guard self.aiWorkspaceGeneration == generation, self.currentTeamID == nil,
            self.meeting(id: id)?.privacy == original.privacy,
            self.meeting(id: id)?.hasSameAudioInput(as: original) == true else { return .cancelled }
      self.updateMeetingTransiently(id) { $0.status = .transcribing(progress) }

      // Only a real engine's transcript is ever stored. When none can run, the
      // record says so and keeps the audio for a retry — never sample text.
      await self.realtimeTranscriber.waitUntilStopped()
      guard !Task.isCancelled else { return .cancelled }
      guard self.aiWorkspaceGeneration == generation, self.currentTeamID == nil, self.meeting(id: id)?.privacy == original.privacy,
            self.meeting(id: id)?.hasSameAudioInput(as: original) == true,
            (onDeviceOnly || EngineAvailability.currentTranscriptionEngine() == selectedEngine),
            EngineAvailability.currentTranscriptionLanguage() == selectedLanguage,
            EngineAvailability.currentTranscriptionProvider() == selectedProvider else { return .cancelled }
      let engineStartedAt = Date()
      if let preparingSince {
        self.performance.record(
          "処理（文字起こし開始まで）",
          milliseconds: engineStartedAt.timeIntervalSince(preparingSince) * 1_000
        )
      }
      let outcome = await TranscriptionService.transcribe(
        fileURL: original.audioURL,
        vocabulary: self.transcriptionVocabulary,
        cloudVocabulary: self.processingVocabulary(external: true),
        onDeviceOnly: onDeviceOnly,
        recordingManifest: original.recordingAudioManifest, recordingDirectory: MediaFiles.directory,
        onProgress: { progress in
          Task { @MainActor [weak self] in
            // A late tick must not bring back a job that has ended.
            guard let self, self.processing.isActive(id) else { return }
            self.transcriptionProgress[id] = progress
            self.reportProcessingLease(for: id, step: progress.label ?? "文字に起こしています")
          }
        },
        authorizeCloud: { [weak self] in
          guard let self, !Task.isCancelled, self.aiWorkspaceGeneration == generation,
                self.currentTeamID == nil, !self.isRestoring,
                let current = self.meeting(id: id), current.hasSameAudioInput(as: original),
                current.privacy == original.privacy,
                RecordAccessPolicy.allows(current.effectivePrivacy, purpose: .cloudAI),
                EngineAvailability.currentTranscriptionEngine() == selectedEngine,
                EngineAvailability.currentTranscriptionProvider() == selectedProvider,
                EngineAvailability.currentTranscriptionLanguage() == selectedLanguage else { return false }
          return true
        }
      )
      if preparingSince != nil {
        self.performance.record(
          "処理（文字起こし実行）",
          milliseconds: Date.now.timeIntervalSince(engineStartedAt) * 1_000
        )
      }
      return outcome
    } apply: { [weak self] outcome in
      self?.transcriptionProgress[id] = nil
      guard let self, !Task.isCancelled else { return }
      guard ProtectedDataGate.isAvailable else {
        // A lock during an engine run is not an engine failure. Keep the audio
        // and retry automatically once protected data is available again.
        self.lockedDeferredTranscriptionIDs.insert(id)
        self.lockedDeferredTranscriptionOptions[id] = (onDeviceOnly, automaticallySummarize)
        Task { [weak self] in
          await ProtectedDataGate.waitUntilAvailable()
          guard !Task.isCancelled else { return }
          await self?.resumeAfterProtectedDataAvailable()
        }
        return
      }
      guard self.currentTeamID == nil, self.aiWorkspaceGeneration == generation, !self.isRestoring, self.isStoreWritable(),
            let current = self.meeting(id: id) else { return }
      guard current.privacy == original.privacy, current.hasSameAudioInput(as: original),
            ProcessingService.inputRevision(current.transcript) == revision else {
        self.updateMeeting(id) { $0.status = $0.transcript.isEmpty ? .waitingForTranscription : .waitingForSummary }
        self.announce("記録が編集されたため、古い文字起こしは反映しませんでした。音声と文字起こしは残っています。")
        return
      }
      self.applyTranscription(outcome, to: id, automaticallySummarize: automaticallySummarize)
    }
  }

  private func applyTranscription(_ outcome: TranscriptionOutcome, to id: UUID, automaticallySummarize: Bool = false) {
    switch outcome {
    case .segments(let segments):
      let corrected = correctedTranscript(segments)
      guard updateMeeting(id, change: { meeting in
        meeting.transcript = corrected
        meeting.status = .waitingForSummary
        meeting.updatedAt = .now
      }) else { return }
      let title = meeting(id: id)?.title ?? ""
      Task { await TaskCompletionNotifier.notify(kind: "transcription", meetingID: id, meetingTitle: title, success: true) }
      if automaticallyAnalyzesSpeakers, SpeakerModelAssets.isInstalled {
        // Persist the planned summary before speaker analysis starts so an app
        // termination during diarization does not lose the reservation. The
        // queue skips this job while speakerAnalysisIDs holds the record and
        // resumes it as soon as analysis settles.
        let summaryResult = enqueueAutomaticSummaryIfNeeded(for: id, required: automaticallySummarize)
        announce("文字起こしができました。")
        Task { [weak self] in
          guard let self else { return }
          await self.analyzeSpeakers(id)
          guard !Task.isCancelled else { return }
          if summaryResult == .queued || summaryResult == .alreadyPending {
            self.resumePendingSummariesIfNeeded()
          }
          self.settleProcessingLeases()
          self.announce(summaryResult.completionAnnouncement)
        }
      } else {
        let summaryResult = enqueueAutomaticSummaryIfNeeded(for: id, required: automaticallySummarize)
        announce(summaryResult.completionAnnouncement)
      }
    case .unavailable:
      updateMeeting(id) {
        $0.status = .failed("このiPhoneでは文字起こしを使えません。音声は残っています。設定の「文字起こし」で別の方法を選んでください。")
      }
      announce("文字起こしができませんでした。音声は残っています。")
      let title = meeting(id: id)?.title ?? ""
      Task { await TaskCompletionNotifier.notify(kind: "transcription", meetingID: id, meetingTitle: title, success: false) }
    case .failed(let message):
      updateMeeting(id) { $0.status = .failed(message) }
      announce("文字起こしができませんでした。\(message)")
      let title = meeting(id: id)?.title ?? ""
      Task { await TaskCompletionNotifier.notify(kind: "transcription", meetingID: id, meetingTitle: title, success: false) }
    case .nothingRecognized:
      updateMeeting(id) {
        $0.status = .failed("話し声を聞き取れませんでした。音声は残っています。もう一度お試しください。")
      }
      announce("話し声を聞き取れませんでした。")
      let title = meeting(id: id)?.title ?? ""
      Task { await TaskCompletionNotifier.notify(kind: "transcription", meetingID: id, meetingTitle: title, success: false) }
    case .cancelled:
      // Nothing was applied: the record goes back to where it can be started
      // again, rather than being left looking stuck.
      updateMeeting(id) { meeting in
        if case .transcribing = meeting.status {
          meeting.status = .waitingForTranscription
        }
      }
    }
  }
}
