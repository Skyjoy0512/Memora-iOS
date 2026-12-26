import SwiftUI

/// Shown on every main tab while a recording is running, so it is obvious that
/// recording continues and one tap returns to the recording screen. It rises
/// from below after the recording sheet closes, without ever delaying capture.
struct ActiveRecordingStrip: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isShown = false

  var body: some View {
    Button {
      model.isCapturePresented = true
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        if model.isRecordingPaused {
          Color.clear
            .frame(width: 12, height: 12)
            .accessibilityHidden(true)
        } else {
          MemoraRecordingDot(size: 12)
        }

        Text(model.isRecordingPaused ? "録音を一時停止中" : "録音を続けています")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)

        Spacer(minLength: MemoraSpacing.xs)

        MemoraSymbol(width: 44, variant: .compact)
          .accessibilityHidden(true)

        Text(MemoraFormat.duration(model.recordingElapsed))
          .font(MemoraTypography.secondary.monospacedDigit())
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous)
          .strokeBorder(MemoraPalette.textPrimary, lineWidth: 1.5)
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(model.isRecordingPaused ? "録音を一時停止中、録音画面を表示" : "録音を続けています、録音画面を表示")
    .accessibilityHint("録音画面を表示します")
    .offset(y: isShown || reduceMotion ? 0 : 36)
    .opacity(isShown || reduceMotion ? 1 : 0)
    .onAppear {
      guard !isShown else { return }
      guard !reduceMotion else { isShown = true; return }
      withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.18).delay(0.2)) {
        isShown = true
      }
    }
  }
}
