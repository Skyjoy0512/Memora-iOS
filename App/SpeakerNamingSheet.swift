import SwiftUI

/// Every voice of one record on one screen: choosing once names all of that
/// voice's lines. A remembered voice is asked about, never filled in silently.
struct SpeakerNamingSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var invited: [String] = []
  @State private var choices: [String: SpeakerNameChoice] = [:]
  @State private var refused: Set<String> = []
  @State private var enteringID: String?
  @State private var newName = ""
  @State private var isSaving = false
  @State private var didFail = false
  @State private var didPrepare = false
  @State private var memory: VoiceMemoryRequest?
  @State private var player = AudioPlayerService()
  @State private var playingID: String?
  @State private var stopTask: Task<Void, Never>?
  @FocusState private var isNameFocused: Bool

  var body: some View {
    let voices = unnamedVoices
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("\(voices.count)人の声がありました。1回えらぶと、この録音の全部の発言に名前が付きます。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          ForEach(voices) { voice in card(voice) }
          if didFail {
            Text("名前を保存できませんでした。もう一度お試しください。")
              .font(MemoraTypography.fact)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, MemoraSpacing.section)
        .animation(reduceMotion ? nil : MemoraMotion.control, value: choices)
      }
      .scrollDismissesKeyboard(.interactively)
      .background(MemoraPalette.background)
      .safeAreaInset(edge: .bottom, spacing: 0) { actions }
      .navigationTitle("だれの声ですか？")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .navigationDestination(item: $memory) { request in
        VoiceMemoryView(request: request) {
          memory = nil
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .interactiveDismissDisabled(isSaving)
    .onAppear {
      guard !didPrepare else { return }
      didPrepare = true
      SpeakerNamingPreferences.markOffered(meetingID)
      if let eventID = model.meeting(id: meetingID)?.calendarEventID {
        invited = CalendarService.invitedNames(forEventID: eventID)
      }
      // Only the person's own registered voice starts chosen; it can be undone.
      if let own = model.speakerSuggestions(in: meetingID).first(where: { $0.value == .me }) { choices[own.key] = .me }
    }
    .onChange(of: memory) { previous, current in
      // Once a voice has been named, going back must close the whole sheet:
      // the naming list no longer contains that voice and would read as empty.
      if previous != nil, current == nil { dismiss() }
    }
    .onDisappear {
      stopTask?.cancel()
      player.stop()
    }
  }

  private var unnamedVoices: [SpeakerVoice] {
    SpeakerVoice.inRecord(model.meeting(id: meetingID)?.transcript ?? []).filter { $0.name == nil }
  }

  private var actions: some View {
    HStack(spacing: MemoraSpacing.md) {
      Button("あとで") { dismiss() }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
      Button { save() } label: {
        Text("これで決める").frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .disabled(choices.isEmpty || isSaving)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.md)
    .background(MemoraPalette.background)
  }

  // MARK: - One voice

  private func card(_ voice: SpeakerVoice) -> some View {
    let choice = choices[voice.id]
    let suggestion = refused.contains(voice.id) ? nil : model.speakerSuggestions(in: meetingID)[voice.id]
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(spacing: MemoraSpacing.md) {
        face(choice ?? suggestion)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title(choice: choice, suggestion: suggestion))
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(note(voice, choice: choice, suggestion: suggestion))
            .font(MemoraTypography.fact)
            .foregroundStyle(MemoraPalette.textSecondary)
          if choice == nil, let sample = voice.samples.first {
            Text("「\(TranscriptReadability.cleaned(sample.text))」")
              .font(MemoraTypography.fact)
              .foregroundStyle(MemoraPalette.textSecondary)
              .lineLimit(2)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        if voice.samples.first != nil, model.meeting(id: meetingID)?.hasPlaybackAudio == true { playButton(voice) }
      }
      if enteringID == voice.id {
        nameField(voice)
      } else if choice != nil {
        Button("変える") {
          choices[voice.id] = nil
          refused.insert(voice.id)
          InteractionFeedback.shared.send(.tap)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44, fillsWidth: false))
      } else if case .person(let id) = suggestion, let person = model.person(id: id) {
        FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
          Button("\(person.name)さんです") { choose(.person(id), for: voice) }
            .buttonStyle(MemoraButtonStyle(height: 44, fillsWidth: false))
          Button("ちがう") {
            refused.insert(voice.id)
            InteractionFeedback.shared.send(.tap)
          }
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44, fillsWidth: false))
        }
      } else {
        options(voice)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func options(_ voice: SpeakerVoice) -> some View {
    FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
      if !choices.values.contains(.me) {
        Button("自分") { choose(.me, for: voice) }
      }
      ForEach(likelyPeople) { person in
        Button { choose(.person(person.id), for: voice) } label: {
          HStack(spacing: MemoraSpacing.sm) {
            PersonAvatar(name: person.name, size: 24, photoData: person.photoData)
            Text(person.name)
          }
        }
      }
      // Invited, but not in Memora yet: one tap registers the name.
      ForEach(SpeakerInvitation.newNames(invited: invited, among: model.people)
        .filter { name in !choices.values.contains(.newPerson(name)) }.prefix(3), id: \.self) { name in
        Button(name) { choose(.newPerson(name), for: voice) }
      }
      Button("新しい人") {
        newName = ""
        enteringID = voice.id
        isNameFocused = true
        InteractionFeedback.shared.send(.tap)
      }
    }
    .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44, fillsWidth: false))
  }

  private func nameField(_ voice: SpeakerVoice) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      TextField("名前", text: $newName)
        .font(MemoraTypography.body)
        .focused($isNameFocused)
        .submitLabel(.done)
        .onSubmit { finishName(voice) }
        .padding(.horizontal, MemoraSpacing.md)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .background(MemoraPalette.background, in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      Button("決める") { finishName(voice) }
        .buttonStyle(MemoraButtonStyle(height: 44, fillsWidth: false))
        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
  }

  @ViewBuilder
  private func face(_ choice: SpeakerNameChoice?) -> some View {
    if let choice {
      let person = personOf(choice)
      PersonAvatar(name: nameOf(choice), size: 44, photoData: person?.photoData)
    } else {
      Text("？")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: 44, height: 44)
        .overlay { Circle().strokeBorder(MemoraPalette.textSecondary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 4])) }
        .accessibilityHidden(true)
    }
  }

  private func playButton(_ voice: SpeakerVoice) -> some View {
    let isPlaying = playingID == voice.id && player.isPlaying
    return Button { play(voice) } label: {
      MemoraPlayPauseIcon(isPlaying: isPlaying, size: 18)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .background(.memoraChip, in: Circle())
    }
    .buttonStyle(.plain)
    .disabled(model.isRecording)
    .accessibilityLabel(isPlaying ? "止める" : "この声を聞く")
  }

  // MARK: - Words

  private func title(choice: SpeakerNameChoice?, suggestion: SpeakerNameChoice?) -> String {
    if let choice { return nameOf(choice) }
    if let suggestion { return suggestion == .me ? "自分？" : "\(nameOf(suggestion))さん？" }
    return "分からない声"
  }

  private func note(_ voice: SpeakerVoice, choice: SpeakerNameChoice?, suggestion: SpeakerNameChoice?) -> String {
    let time = voice.seconds < 60 ? "\(Int(voice.seconds.rounded()))秒" : MemoraFormat.durationLabel(voice.seconds)
    guard let suggestion, choice == nil || choice == suggestion else { return time }
    return suggestion == .me ? "登録した声と同じ · \(time)" : "前の録音と似た声 · \(time)"
  }

  private func personOf(_ choice: SpeakerNameChoice) -> Person? {
    if case .person(let id) = choice { return model.person(id: id) }
    return nil
  }

  private func nameOf(_ choice: SpeakerNameChoice) -> String {
    switch choice {
    case .me: "自分"
    case .person: personOf(choice)?.name ?? "人"
    case .newPerson(let name): name
    }
  }

  /// People tagged here first, then the ones met most often.
  /// People from the calendar event first, then those already on the note,
  /// then the people met most often. Nobody is chosen without a tap.
  private var likelyPeople: [Person] {
    let taken = choices.values
    let onNote = model.participants(in: meetingID)
    let fromEvent = SpeakerInvitation.people(invited: invited, among: model.people)
    let tagged = fromEvent + onNote.filter { person in !fromEvent.contains { $0.id == person.id } }
    let often = model.people.filter { person in !tagged.contains { $0.id == person.id } }
      .sorted { model.meetingCount(forPerson: $0.id) > model.meetingCount(forPerson: $1.id) }
    return (tagged + often).filter { !taken.contains(.person($0.id)) }.prefix(max(4, fromEvent.count)).map(\.self)
  }

  // MARK: - Actions

  private func choose(_ choice: SpeakerNameChoice, for voice: SpeakerVoice) {
    choices[voice.id] = choice
    InteractionFeedback.shared.send(.selection)
  }

  private func finishName(_ voice: SpeakerVoice) {
    let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
    enteringID = nil
    choose(.newPerson(name), for: voice)
  }

  private func play(_ voice: SpeakerVoice) {
    guard let sample = voice.samples.first, let input = model.meeting(id: meetingID)?.audioPlaybackInput else { return }
    stopTask?.cancel()
    if playingID == voice.id, player.isPlaying {
      player.pause()
      return
    }
    playingID = voice.id
    player.load(input: input, title: "声を聞く")
    player.seek(to: sample.timestamp)
    player.play()
    stopTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(min(8, max(2, SpeakerVoice.length(sample)))))
      if !Task.isCancelled { player.pause() }
    }
  }

  private func save() {
    guard !isSaving else { return }
    isSaving = true
    didFail = false
    player.stop()
    let answered = choices
    Task {
      let saved = await model.nameSpeakers(in: meetingID, choices: answered)
      isSaving = false
      guard saved else {
        didFail = true
        InteractionFeedback.shared.send(.error)
        return
      }
      InteractionFeedback.shared.send(.success)
      if let request = VoiceMemoryRequest.next(after: answered, meetingID: meetingID, model: model) { memory = request }
      else { dismiss() }
    }
  }
}
