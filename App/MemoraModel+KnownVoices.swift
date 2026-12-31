import Foundation

extension MemoraModel {
  func reloadKnownVoices() {
    knownVoices = KnownVoiceStore.loadAll().filter { voice in voice.personID.map { person(id: $0) != nil } == true }
  }

  func knownVoice(of personID: UUID) -> SpeakerProfile? { knownVoices.first { $0.personID == personID } }

  // MARK: - Names

  /// Which remembered voice each unnamed cluster sounded like.
  func speakerSuggestions(in meetingID: UUID) -> [String: SpeakerNameChoice] {
    guard let record = meeting(id: meetingID) else { return [:] }
    var found: [String: SpeakerNameChoice] = [:]
    for hint in speakerNameHints where hint.recordID == meetingID {
      if let personID = knownVoices.first(where: { $0.id == hint.profileID && $0.isEnabled })?.personID {
        found[hint.speakerID] = .person(personID)
      }
    }
    if let own = currentSpeakerTaskEvidence(for: record)?.speakerID { found[own] = .me }
    return found
  }

  func storeSpeakerNameHints(_ found: [String: UUID], recordID: UUID) {
    let kept = speakerNameHints.filter { $0.recordID != recordID }
    let updated = found.sorted { $0.key < $1.key }.map { SpeakerNameHint(recordID: recordID, speakerID: $0.key, profileID: $0.value) } + kept
    let limited = Array(updated.prefix(SpeakerNameHint.maximumEntries))
    guard limited != speakerNameHints, persistNow(limited, forKey: SpeakerNameHint.storageKey) else { return }
    speakerNameHints = limited
  }

  /// Names every answered voice of a record in one save, and tags the people.
  func nameSpeakers(in meetingID: UUID, choices: [String: SpeakerNameChoice]) async -> Bool {
    guard !choices.isEmpty, !isRestoring, currentTeamID == nil, isStoreWritable(), let before = meeting(id: meetingID) else { return false }
    let suggested = speakerSuggestions(in: meetingID)
    var names: [String: String] = [:]
    var personIDs: [UUID] = []
    var resolved = choices
    for (speakerID, choice) in choices.sorted(by: { $0.key < $1.key }) {
      switch choice {
      case .me: names[speakerID] = "自分"
      case .person(let id):
        guard let person = person(id: id) else { return false }
        names[speakerID] = person.name
        personIDs.append(id)
      case .newPerson(let name):
        guard let person = people.first(where: { Self.isSameName($0.name, name) }) ?? addPerson(name: name) else { return false }
        names[speakerID] = person.name
        personIDs.append(person.id)
        resolved[speakerID] = .person(person.id)
      }
    }
    let evidence = currentSpeakerTaskEvidence(for: before)
    let saved = await commitMeetingChange(meetingID) { record in
      let before = record.transcript
      for index in record.transcript.indices {
        guard let id = record.transcript[index].speakerID, let name = names[id],
              // A line corrected by hand stays as it was corrected.
              record.transcript[index].identificationStatus != .manual else { continue }
        record.transcript[index].speaker = name
        record.transcript[index].speakerIsCertain = true
        record.transcript[index].identificationStatus = .manual
      }
      Self.followSpeakerNames(before: before, in: &record)
      let known = record.participantIDs ?? []
      let added = personIDs.filter { !known.contains($0) }
      if !added.isEmpty { record.participantIDs = known + added }
      record.updatedAt = .now
    }
    guard saved else { return false }
    countKnownVoiceAnswers(suggested: suggested, choices: resolved)
    keepSpeakerTaskEvidence(evidence, in: meetingID)
    storeSpeakerNameHints([:], recordID: meetingID)
    knowledgeSourceChanged(meetingID: meetingID)
    reconsiderTaskOwners(in: meetingID)
    return true
  }

  /// How often a suggestion was right, shown beside each voice in settings.
  private func countKnownVoiceAnswers(suggested: [String: SpeakerNameChoice], choices: [String: SpeakerNameChoice]) {
    for (speakerID, suggestion) in suggested {
      guard case .person(let personID) = suggestion, let answer = choices[speakerID],
            var voice = knownVoice(of: personID) else { continue }
      if answer == suggestion { voice.confirmedCount = (voice.confirmedCount ?? 0) + 1 }
      else { voice.mistakenCount = (voice.mistakenCount ?? 0) + 1 }
      replaceKnownVoice(voice)
    }
  }

  // MARK: - Remembering a voice

  /// Learns a voice from the lines already told apart in a record. `personID`
  /// is nil for the person's own. Others are only learned after they agreed.
  func rememberVoice(speakerID: String, in meetingID: UUID, personID: UUID?, consentAt: Date) async throws {
    guard let record = meeting(id: meetingID), let input = record.audioPlaybackInput else { throw SpeakerProcessingFailure.noSpeech }
    guard let spans = SpeakerVoice.clipSpans(of: speakerID, in: record.transcript) else { throw SpeakerProcessingFailure.noSpeech }
    let clip = try await VoiceClipExporter.export(spans, from: input)
    defer { try? VoiceProfileFiles.remove(clip.lastPathComponent) }
    guard let personID else {
      try await enrollCurrentSpeaker(fileURLs: [clip], consentAt: consentAt, keepsSample: false) { _, _ in }
      return
    }
    guard !isEnrollingSpeaker, speakerAnalysisIDs.isEmpty, !isRecording, !isPreparingCapture else { throw SpeakerProcessingFailure.busy }
    isEnrollingSpeaker = true
    defer { isEnrollingSpeaker = false }
    let result = try await FluidSpeakerDiarizationService.shared.analyze(clip)
    let quality = try await VoiceSampleAnalyzer.shared.assess(clip, intervals: result.intervals)
    try Task.checkCancellation()
    var voice = try VoiceEnrollmentBuilder.profile(results: [result], qualities: [quality], consentAt: consentAt)
    guard let person = person(id: personID), !isRestoring, isStoreWritable() else { throw SpeakerProcessingFailure.storageFailure }
    voice.isCurrentUser = false
    voice.personID = personID
    voice.displayName = person.name
    let previous = knownVoice(of: personID)
    try KnownVoiceStore.save(voice)
    if let previous { try? KnownVoiceStore.remove(previous.id) }
    knownVoices = knownVoices.filter { $0.personID != personID } + [voice]
  }

  func setKnownVoice(_ id: UUID, enabled: Bool) {
    guard var voice = knownVoices.first(where: { $0.id == id }) else { return }
    voice.isEnabled = enabled
    replaceKnownVoice(voice)
  }

  @discardableResult
  func forgetVoice(of personID: UUID) -> Bool {
    guard let voice = knownVoice(of: personID) else { return true }
    do {
      try KnownVoiceStore.remove(voice.id)
      knownVoices.removeAll { $0.id == voice.id }
      let hints = speakerNameHints.filter { $0.profileID != voice.id }
      if hints != speakerNameHints, persistNow(hints, forKey: SpeakerNameHint.storageKey) { speakerNameHints = hints }
      return true
    } catch {
      announce("声を消せませんでした。もう一度お試しください。")
      return false
    }
  }

  private func replaceKnownVoice(_ voice: SpeakerProfile) {
    var updated = voice
    updated.updatedAt = .now
    guard let index = knownVoices.firstIndex(where: { $0.id == voice.id }), (try? KnownVoiceStore.save(updated)) != nil else { return }
    knownVoices[index] = updated
  }
}
