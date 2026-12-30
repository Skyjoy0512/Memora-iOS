import Foundation

extension MemoraModel {
  func analyzeSpeakers(_ id: UUID) async {
    guard currentTeamID == nil, !isEnrollingSpeaker, !speakerAnalysisIDs.contains(id), !processing.isActive(id), !isRestoring, isStoreWritable(),
          let record = meeting(id: id) else { return }
    guard !record.transcript.isEmpty else { return }
    guard record.transcript.contains(where: { $0.endTime != nil }) else {
      speakerAnalysisMessages[id] = "この文字起こしには発言の終了時刻がありません。自動の話者割り当ては行いません。話者名は手動で編集できます。"
      return
    }
    struct Part { var url: URL; var offset: TimeInterval }
    var parts: [Part] = []
    if let manifest = record.recordingAudioManifest, manifest.parts.count > 1 {
      for part in manifest.parts {
        guard let url = MediaFiles.resolve(part.fileName) else {
          speakerAnalysisMessages[id] = "分割音声の一部が見つからないため、話者解析を実行できません。音声ファイルを確認してください。"
          return
        }
        parts.append(Part(url: url, offset: Double(part.frameOffset) / Double(manifest.sampleRate)))
      }
    } else if let audioURL = record.audioURL {
      parts = [Part(url: audioURL, offset: 0)]
    } else {
      speakerAnalysisMessages[id] = "解析できる音声ファイルがないため、話者解析を実行できません。"
      return
    }
    let audioURL = record.audioURL
    let originalTranscript = record.transcript
    let revision = ProcessingService.inputRevision(record.transcript)
    let generation = aiWorkspaceGeneration
    let enrollmentRevision = speakerEnrollmentRevision
    // Locked storage at launch leaves the list empty.
    if knownVoices.isEmpty { reloadKnownVoices() }
    speakerAnalysisIDs.insert(id)
    speakerAnalysisMessages[id] = "端末内で話者を解析しています…"
    defer {
      speakerAnalysisIDs.remove(id)
      refreshAutomaticSummaryReservationAfterSpeakerAnalysis(for: id, originalTranscript: originalTranscript)
    }
    do {
      let service: any SpeakerDiarizationService = FluidSpeakerDiarizationService.shared
      let result: SpeakerAnalysisResult
      if parts.count > 1, parts.count == record.recordingAudioManifest?.parts.count {
        result = try await service.analyze(parts: parts.map { ($0.url, $0.offset) })
      } else {
        result = try await service.analyze(parts[0].url)
      }
      try Task.checkCancellation()
      guard !isRestoring, currentTeamID == nil, aiWorkspaceGeneration == generation, isStoreWritable(),
            let current = meeting(id: id), current.audioURL == audioURL, current.privacy == record.privacy,
            current.recordingAudioManifest == record.recordingAudioManifest,
            ProcessingService.inputRevision(current.transcript) == revision else {
        speakerAnalysisMessages[id] = "記録が変わったため解析結果は反映しませんでした。"
        return
      }
      let aligned = SpeakerTranscriptAligner.realigned(current.transcript, intervals: result.intervals, minimumDuration: 1)
      var updated = current
      updated.transcript = aligned
      updated.updatedAt = .now
      var baseline = current
      baseline.transcript = originalTranscript
      guard saveMeetingRefreshingAutomaticSummary(updated, baseline: baseline) else {
        speakerAnalysisMessages[id] = "話者の情報を保存できませんでした。音声と文字起こしは残っています。もう一度お試しください。"
        return
      }
      let matched = aligned.filter { $0.identificationStatus == .anonymous }.count
      var message = "\(matched)件の発言に匿名の話者を割り当てました。手動で確認・修正できます。"
      var storedCandidate = false
      if currentTeamID == nil, isStoreWritable() {
        var candidate: SpeakerTaskOwnershipEvidence?
        if speakerEnrollmentRevision == enrollmentRevision,
           let profile = speakerProfile, profile.isEnabled, profile.isValid {
          do {
            let limits = Self.speakerTaskMatchLimits
            if let winner = try SpeakerIdentificationService.selfMatch(
              profile: profile, result: result,
              minimumSimilarity: limits.similarity, minimumLead: limits.lead,
              minimumEligibleSpeech: limits.speech),
               aligned.contains(where: {
                 $0.identificationStatus == .anonymous && $0.speakerID == winner.speakerID
               }),
               let fingerprint = SummaryEvidence.fingerprint(aligned) {
              candidate = SpeakerTaskOwnershipEvidence(
                recordID: id, speakerID: winner.speakerID, profileID: profile.id,
                profileUpdatedAt: profile.updatedAt, transcriptFingerprint: fingerprint,
                similarity: winner.similarity)
            }
          } catch SpeakerProcessingFailure.modelMismatch {
            message += " 声のモデルが変わったため再登録が必要です。"
          } catch { }
        }
        let limits = Self.speakerTaskMatchLimits
        storeSpeakerNameHints(KnownVoiceMatcher.suggestions(knownVoices, result: result,
          minimumSimilarity: limits.similarity, minimumLead: limits.lead, minimumSpeech: limits.speech)
          .filter { $0.key != candidate?.speakerID }, recordID: id)
        if let entries = replacingSpeakerTaskEvidence(recordID: id, candidate: candidate),
           persistNow(entries, forKey: SpeakerTaskOwnershipEvidence.storageKey) {
          storedCandidate = candidate != nil
        }
      }
      if storedCandidate { message += " 登録した声と一致する話者の候補があります。" }
      speakerAnalysisMessages[id] = message
      reconsiderTaskOwners(in: id)
    } catch is CancellationError {
      speakerAnalysisMessages[id] = "解析を止めました。音声と文字起こしは残っています。"
    } catch {
      speakerAnalysisMessages[id] = "話者解析を完了できませんでした。\(error.memoraUserMessage)"
    }
  }

  /// Naming one voice changes the transcript the evidence was tied to. The
  /// person's own voice is still the same cluster unless that one was named.
  func keepSpeakerTaskEvidence(_ evidence: SpeakerTaskOwnershipEvidence?, in meetingID: UUID) {
    guard var evidence, let record = meeting(id: meetingID),
          let fingerprint = SummaryEvidence.fingerprint(record.transcript),
          record.transcript.contains(where: { $0.identificationStatus == .anonymous && $0.speakerID == evidence.speakerID }),
          !record.transcript.contains(where: { $0.identificationStatus == .manual && $0.speakerID == evidence.speakerID }) else { return }
    evidence.transcriptFingerprint = fingerprint
    if let entries = replacingSpeakerTaskEvidence(recordID: meetingID, candidate: evidence) {
      persistNow(entries, forKey: SpeakerTaskOwnershipEvidence.storageKey)
    }
  }

  func currentSpeakerTaskEvidence(for record: Meeting) -> SpeakerTaskOwnershipEvidence? {
    guard currentTeamID == nil, !isRestoring, !isStoreProtected,
          let stored = meeting(id: record.id), stored == record,
          let profile = speakerProfile, profile.isEnabled, profile.isValid,
          let fingerprint = SummaryEvidence.fingerprint(record.transcript),
          let entries = speakerTaskEvidenceEntries() else { return nil }
    let limits = Self.speakerTaskMatchLimits
    return entries.first { evidence in
      evidence.matches(recordID: record.id, profile: profile,
                       transcriptFingerprint: fingerprint,
                       minimumSimilarity: limits.similarity)
        && record.transcript.contains {
          $0.identificationStatus == .anonymous && $0.speakerID == evidence.speakerID
        }
    }
  }

  private func replacingSpeakerTaskEvidence(recordID: UUID,
      candidate: SpeakerTaskOwnershipEvidence?) -> [SpeakerTaskOwnershipEvidence]? {
    guard let entries = speakerTaskEvidenceEntries() else { return nil }
    let retained = entries.filter { $0.recordID != recordID }
    let updated = candidate.map { [$0] + retained } ?? retained
    return Array(updated.prefix(SpeakerTaskOwnershipEvidence.maximumEntries))
  }

  private func speakerTaskEvidenceEntries() -> [SpeakerTaskOwnershipEvidence]? {
    switch RecordStore.loadLatestData(SpeakerTaskOwnershipEvidence.storageKey) {
    case .absent:
      return []
    case .failed:
      return nil
    case .data(let data):
      // Unreadable bytes must fail closed, like a failed read: overwriting them
      // with a new candidate would silently discard every prior entry.
      return try? JSONDecoder().decode([SpeakerTaskOwnershipEvidence].self, from: data)
    }
  }
}
