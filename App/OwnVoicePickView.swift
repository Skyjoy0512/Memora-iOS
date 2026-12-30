import SwiftUI

/// Choosing one's own voice from a record instead of reading a text aloud.
struct OwnVoicePickView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var recordID: UUID?
  @State private var selected: String?
  @State private var playingID: String?
  @State private var request: VoiceMemoryRequest?
  @State private var player = AudioPlayerService()
  @State private var stopTask: Task<Void, Never>?

  var body: some View {
    let records = self.records
    let meeting = (recordID ?? records.first?.id).flatMap { model.meeting(id: $0) }
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        if let meeting {
          Text("この中の、どれが自分の声ですか？")
            .memoraCalmTitle(28)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          Menu {
            ForEach(records) { record in Button(record.displayTitle) { choose(record.id) } }
          } label: {
            HStack(spacing: MemoraSpacing.xs) {
              Text("「\(meeting.displayTitle)」から")
              Image(icon: .chevronDown, size: MemoraIconMetrics.accessory)
            }
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minHeight: MemoraSpacing.touchTarget)
          }
          .accessibilityLabel("録音を選ぶ、\(meeting.displayTitle)")
          ForEach(voices(in: meeting)) { voice in row(voice, meeting: meeting) }
        } else {
          MemoraEmptyState(illustration: .voice, title: "選べる録音がありません",
            message: "「録音のあとに声ごとに分ける」をオンにして録音すると、ここから選べます。")
            .padding(.top, MemoraSpacing.section)
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.bottom, MemoraSpacing.section)
    }
    .background(MemoraPalette.background)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if let meeting {
        Button {
          guard let selected else { return }
          player.stop()
          request = VoiceMemoryRequest(meetingID: meeting.id, speakerID: selected, personID: nil)
        } label: { Text("この声を登録").frame(maxWidth: .infinity) }
          .buttonStyle(MemoraButtonStyle(height: 52))
          .disabled(selected == nil)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.vertical, MemoraSpacing.md)
          .background(MemoraPalette.background)
      }
    }
    .navigationTitle("自分の声")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .navigationDestination(item: $request) { request in VoiceMemoryView(request: request) { dismiss() } }
    .onDisappear {
      stopTask?.cancel()
      player.stop()
    }
  }

  private var records: [Meeting] {
    model.meetings.sorted { $0.createdAt > $1.createdAt }.lazy
      .filter { $0.hasPlaybackAudio && !voices(in: $0).isEmpty }.prefix(12).map(\.self)
  }

  private func voices(in meeting: Meeting) -> [SpeakerVoice] {
    SpeakerVoice.inRecord(meeting.transcript).filter {
      !$0.samples.isEmpty && ($0.name == nil || $0.name == "自分")
        && SpeakerVoice.clipSpans(of: $0.id, in: meeting.transcript) != nil
    }
  }

  private func choose(_ id: UUID) {
    recordID = id
    selected = nil
    player.stop()
  }

  private func row(_ voice: SpeakerVoice, meeting: Meeting) -> some View {
    let isSelected = selected == voice.id
    let ink = isSelected ? MemoraPalette.actionLabel : MemoraPalette.textPrimary
    return HStack(spacing: MemoraSpacing.md) {
      Button { play(voice, meeting: meeting) } label: {
        MemoraPlayPauseIcon(isPlaying: playingID == voice.id && player.isPlaying, size: 18)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .background(isSelected ? AnyShapeStyle(MemoraPalette.actionLabel) : AnyShapeStyle(.memoraChip), in: Circle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("この声を聞く")
      Button {
        selected = voice.id
        InteractionFeedback.shared.send(.selection)
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text("「\(TranscriptReadability.cleaned(voice.samples.first?.text ?? ""))」")
            .font(MemoraTypography.secondary)
            .multilineTextAlignment(.leading)
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
          if isSelected { Image(icon: .checkmark, size: MemoraIconMetrics.glyph).accessibilityHidden(true) }
        }
        .foregroundStyle(ink)
        .frame(minHeight: MemoraSpacing.rowDetailedHeight)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .background(isSelected ? MemoraPalette.action : MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func play(_ voice: SpeakerVoice, meeting: Meeting) {
    guard let sample = voice.samples.first, let input = meeting.audioPlaybackInput else { return }
    stopTask?.cancel()
    if playingID == voice.id, player.isPlaying { player.pause(); return }
    playingID = voice.id
    player.load(input: input, title: "声を聞く")
    player.seek(to: sample.timestamp)
    player.play()
    stopTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(min(8, max(2, SpeakerVoice.length(sample)))))
      if !Task.isCancelled { player.pause() }
    }
  }
}
