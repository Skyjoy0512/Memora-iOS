import SwiftUI

/// The recording's transport, shown under the meeting once playback has been
/// started from the toolbar. The resting row keeps play, position and time in
/// one compact card; tapping the time opens the skip and speed controls so
/// they stay available without crowding the reading surface.
struct MeetingPlaybackBar: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var player: AudioPlayerService

  @State private var showsControls = false
  @State private var speechStarts: [TimeInterval] = []

  var body: some View {
    VStack(spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.xs) {
        playButton
        MeetingPlaybackScrubber(
          player: player,
          duration: playbackDuration,
          speechStarts: speechStarts,
          isDisabled: model.isRecording,
          togglesControls: { toggleControls() }
        )
      }
      .frame(minHeight: MinutesLayout.playbackHeight)

      if showsControls {
        transportRow
          .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
      }

      if model.isRecording {
        Text("録音中は再生できません")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .padding(.leading, MemoraSpacing.xs)
    .padding(.trailing, MemoraSpacing.md)
    .padding(.vertical, showsControls ? MemoraSpacing.md : 0)
    .padding(.horizontal, -MemoraSpacing.xs)
    .memoraGlass(in: RoundedRectangle(cornerRadius: MinutesLayout.playbackRadius, style: .continuous))
    .accessibilityElement(children: .contain)
    .task(id: activeTranscript) {
      guard let record = activeMeeting else {
        speechStarts = []
        return
      }
      let lanes = MemoraTalkLane.lanes(for: activeTranscript ?? [], duration: record.duration)
      var starts: [TimeInterval] = []
      for lane in lanes {
        for span in lane.spans where !starts.contains(where: { abs($0 - span.start) < 0.05 }) {
          starts.append(span.start)
        }
      }
      speechStarts = starts.sorted()
    }
  }

  private var activeMeeting: Meeting? {
    model.activeDetailMeetingID.flatMap { model.meeting(id: $0) }
  }

  private var activeTranscript: [TranscriptSegment]? {
    activeMeeting?.transcript
  }

  private var playbackDuration: TimeInterval {
    player.duration > 0 ? player.duration : (activeMeeting?.duration ?? 0)
  }

  private var playButton: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      player.toggle()
    } label: {
      MemoraPlayPauseIcon(isPlaying: player.isPlaying)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(model.isRecording)
    .accessibilityLabel(player.isPlaying ? "一時停止" : "再生")
    .accessibilityIdentifier(player.isPlaying ? MemoraIcon.pauseFill.rawValue : MemoraIcon.playFill.rawValue)
  }

  private var transportRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Button { skip(-15) } label: {
        Label("15秒戻す", icon: .gobackward15, size: MemoraIconMetrics.glyph).labelStyle(.iconOnly)
          .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget).contentShape(Rectangle())
      }
      Button { skip(15) } label: {
        Label("15秒送る", icon: .goforward15, size: MemoraIconMetrics.glyph).labelStyle(.iconOnly)
          .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget).contentShape(Rectangle())
      }

      Spacer(minLength: 0)

      MeetingPlaybackSpeedDial(rate: player.rate) { newRate in
        player.rate = newRate
      }
    }
    .buttonStyle(.plain)
    .disabled(model.isRecording)
    .foregroundStyle(model.isRecording ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
  }

  private func skip(_ delta: TimeInterval) {
    InteractionFeedback.shared.send(.tap)
    player.skip(by: delta)
  }

  private func toggleControls() {
    showsControls.toggle()
  }
}
