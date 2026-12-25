import SwiftUI

/// Shown on every main tab while a recording is running, so it is obvious that
/// recording continues and one tap returns to the recording screen.
struct ActiveRecordingStrip: View {
  @Environment(MemoraModel.self) private var model

  var body: some View {
    Button {
      model.isCapturePresented = true
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: model.isRecordingPaused ? .pauseFill : .waveform)
          .foregroundStyle(MemoraPalette.danger)

        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(model.isRecordingPaused ? "録音を一時停止中" : "録音を続けています")
            .font(MemoraTypography.body.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
        }

        Spacer()

        Text(MemoraFormat.duration(model.recordingElapsed))
          .font(MemoraTypography.secondary.monospacedDigit().weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .padding(MemoraSpacing.lg)
      .background(MemoraPalette.danger.opacity(0.08), in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityHint("録音画面を表示します")
  }
}
