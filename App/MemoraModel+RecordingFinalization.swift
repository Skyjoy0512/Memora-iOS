import Foundation

extension MemoraModel {
  func stopCapture() async {
    guard isRecording, !isSavingCapture else { return }
    isSavingCapture = true
    let startedAt = Date()
    let diagnostic = AudioProcessingDiagnostics.begin(.recordingFinalization)
    var diagnosticOutcome: AudioDiagnosticReport.Outcome = .cancelled
    defer {
      diagnostic?.finish(Task.isCancelled ? .cancelled : diagnosticOutcome)
      isSavingCapture = false
      performance.record(
        "保存（録音の確定）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000
      )
    }

    let audioURL = recordingURL
    let workspaceGeneration = aiWorkspaceGeneration
    let originalDraftID = recordingDraft?.id, originalDraftName = recordingDraft?.fileName
    #if !MEMORA_HOST_CHECKS
    let chunkRecordingID = recordingDraft?.id ?? recordingDraft?.audioManifest?.recordingID
    var chunkSessionHandedOff = false
    defer {
      if !chunkSessionHandedOff, let chunkRecordingID {
        Task { await RecordingChunkTranscription.shared.cancel(recordingID: chunkRecordingID) }
      }
    }
    #endif
    func ownsStoppedCapture() -> Bool {
      !Task.isCancelled && !isRestoring && !isStoreProtected && !isRecording &&
        recordingURL == audioURL && aiWorkspaceGeneration == workspaceGeneration &&
        recordingDraft?.id == originalDraftID && recordingDraft?.fileName == originalDraftName
    }
    let writerManifest = await recorder.stopContinuous()
    stopRecorder()
    await endLiveActivity()
    guard ownsStoppedCapture() else { return }
    // Persist the writer's verified manifest before verification reads the
    // originals, so the draft and the files describe the same frame timeline.
    if let writerManifest, var draft = recordingDraft {
      draft.audioManifest = writerManifest
      if let last = writerManifest.parts.last {
        let url = MediaFiles.resolve(last.fileName)
          ?? MediaFiles.directory.appendingPathComponent(last.fileName)
        if MediaFiles.reference(for: url) == last.fileName {
          draft.fileName = last.fileName
          recordingURL = url
        }
      }
      recordingDraft = draft
    }
    let checkpoint = diagnostic?.begin(.persistence)
    let checkpointed = await checkpointRecordingDraft()
    diagnostic?.end(checkpoint, outcome: checkpointed ? .success : .failed)
    guard ownsStoppedCapture() else { return }
    let draft = recordingDraft
    let recordID = draft?.id ?? draft?.audioManifest?.recordingID ?? UUID()
    guard draft?.audioManifest.map({ $0.isValid(for: recordID, activeFileName: draft?.fileName) }) ?? true else {
      recordingErrorMessage = RecordingAudioValidation.manifestNotice
      return
    }
    func isCurrent() -> Bool {
      ownsStoppedCapture() && recordingDraft == draft
    }
    let verification = diagnostic?.begin(.verification)
    let inspection = await inspectRecordingDraft(draft, legacyURL: audioURL)
    guard isCurrent() else { return }
    guard !meetings.contains(where: { $0.id == recordID }),
          !lifeLogEntries.contains(where: { $0.id == recordID }) else { return }
    let duration = inspection.duration
    diagnostic?.setAudioSeconds(duration)
    diagnostic?.end(verification, outcome: duration == nil ? .unavailable : .success)
    let notice = inspection.notice
    #if !MEMORA_HOST_CHECKS
    let precomputedTranscript: [TranscriptSegment]? = await RecordingChunkTranscription.shared.finish(
      recordingID: recordID, manifest: draft?.audioManifest ?? inspection.manifest ?? .starting(id: recordID, fileName: "missing.m4a"),
      directory: MediaFiles.directory,
      storageSafe: (try? SourceMediaStaging.availableBytes(MediaFiles.directory)) ?? 0 >= SourceMediaStaging.minimumAvailableBytes)
    chunkSessionHandedOff = true
    #endif

    var meeting = Meeting(
      id: recordID,
      title: recordingTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? "新しい会話"
        : recordingTitle.trimmingCharacters(in: .whitespacesAndNewlines),
      createdAt: recordingStartedAt ?? .now,
      duration: duration ?? 0,
      source: .recording,
      status: inspection.canProcess ? .transcribing(0.12) : .failed(notice),
      summary: !inspection.canProcess ? notice : "録音を保存しました。文字起こしを準備しています。",
      keyPoints: [],
      decisions: [],
      openQuestions: [],
      transcript: [],
      spaceID: ProjectFiling.existingProject(recordingSpaceID, in: spaces),
      audioURL: inspection.playbackURL
    )
    meeting.libraryVisibility = meeting.spaceID == nil ? .visible : .projectOnly
    meeting.originalAudioFileNames = draft?.audioManifest?.fileNames ?? []
    meeting.recordingAudioManifest = inspection.manifest
    meeting.notes = recordingNote
    meeting.recordingMarkers = RecordingMarker.validated(recordingMarkers, duration: duration)
    #if !MEMORA_HOST_CHECKS
    if let precomputedTranscript, !precomputedTranscript.isEmpty, inspection.canProcess {
      meeting.transcript = correctedTranscript(precomputedTranscript)
      meeting.status = .waitingForSummary
    }
    #endif
    meeting.calendarEventID = captureEvent?.id
    meeting.calendarSeriesID = captureSeriesID
    captureEvent = nil
    captureSeriesID = nil
    // Withhold the new row and journal entry from any other save until this
    // capture's own transaction lands both with the draft removal.
    uncommittedRecordingMeetingID = meeting.id
    uncommittedRecordingEntryID = meeting.id
    meetings.insert(meeting, at: 0)
    lifeLogEntries.insert(
      LifeLogEntry(
        id: meeting.id,
        createdAt: meeting.createdAt,
        title: meeting.title,
        summary: !inspection.canProcess ? "録音の情報は残っています。音声ファイルを確認してください。" : "iPhoneで新しい音声を記録しました。",
        source: .iphone,
        meetingID: meeting.id
      ),
      at: 0
    )
    // While the device is locked the complete-protected database cannot be
    // written. Keep the finalized audio and separate draft, leave the in-memory
    // record withheld, and save automatically once protected data is available.
    if !ProtectedDataGate.isAvailable {
      persistenceFailureMessage = nil
      hasUnsavedRecording = true
      isAwaitingUnlockToSaveRecording = true
      isUnsavedRecordingAlertPresented = false
      pendingMeetingNavigationID = meeting.id
      isCapturePresented = false
      return
    }
    // The record, its journal entry and the draft removal are one commit: the
    // draft is only gone once the record is stored, so a failure or a stop here
    // leaves the audio recoverable rather than lost. On failure the draft stays
    // and the next launch rebuilds the record from it (with the same id), so no
    // duplicate is made.
    let persistence = diagnostic?.begin(.persistence)
    let committed = await commitRecordingSave()
    diagnostic?.end(persistence, outcome: committed ? .success : .failed)
    diagnosticOutcome = committed && inspection.canProcess ? .success : .failed
    guard committed else {
      guard isCurrent() else { return }
      if !ProtectedDataGate.isAvailable {
        persistenceFailureMessage = nil
        hasUnsavedRecording = true
        isAwaitingUnlockToSaveRecording = true
        isUnsavedRecordingAlertPresented = false
        pendingMeetingNavigationID = meeting.id
        isCapturePresented = false
        return
      }
      // Do not take the success path: keep the title, note, audio and draft so
      // the recording can be saved again, and refuse to start another one until
      // it is. The generic save alert is replaced by the recording one.
      persistenceFailureMessage = nil
      hasUnsavedRecording = true
      isAwaitingUnlockToSaveRecording = false
      isUnsavedRecordingAlertPresented = true
      pendingMeetingNavigationID = meeting.id
      isCapturePresented = false
      return
    }
    protectFinalizedRecordingOriginals(draft)
    isAwaitingUnlockToSaveRecording = false
    if recordingDraft == draft { recordingDraft = nil }
    guard !Task.isCancelled, !isRestoring, !isStoreProtected, recordingURL == audioURL,
          aiWorkspaceGeneration == workspaceGeneration else { return }
    noteRealSaveForSampleCleanup()
    finishCaptureSave(meetingID: meeting.id)
    #if !MEMORA_HOST_CHECKS
    if let precomputedTranscript, !precomputedTranscript.isEmpty, inspection.canProcess {
      let result = enqueueAutomaticSummaryIfNeeded(for: meeting.id, required: false)
      if result != .notEnabled { announce(result.completionAnnouncement) }
    }
    #endif
  }
}
