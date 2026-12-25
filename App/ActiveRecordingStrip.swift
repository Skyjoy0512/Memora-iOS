import SwiftUI

/// Shown on every main tab while a recording is running, so it is obvious that
/// recording continues and one tap returns to the recording screen.
struct ActiveRecordingStrip: View {
  @Environment(MemoraModel.self) private var model

  var body: some View {
    Button {
      model.isCapturePresented = true
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        if model.isRecordingPaused {
          Color.clear
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
        } else {
          MemoraRecordingDot(size: 8)
        }

        Text(model.isRecordingPaused ? "録音を一時停止中" : "録音を続けています")
          .font(MemoraTypography.secondary.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)

        Spacer(minLength: MemoraSpacing.xs)

        MemoraSymbol(width: 40, variant: .compact)
          .accessibilityHidden(true)

        Text(MemoraFormat.duration(model.recordingElapsed))
          .font(MemoraTypography.secondary.monospacedDigit().weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .padding(MemoraSpacing.lg)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .strokeBorder(MemoraPalette.textPrimary, lineWidth: 1.5)
      }
    }
    .buttonStyle(.plain)
    .accessibilityHint("録音画面を表示します")
  }
}
