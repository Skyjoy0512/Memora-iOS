import SwiftUI

/// A failed record still keeps its audio and transcript. The screen states what
/// happened, that the recording remains, then offers retry and audio playback.
struct FailureOverview: View {
  var message: String
  var retry: () -> Void
  var showsSummaryDiagnostics = false
  var showsRecordingRemains = false
  var hasAudio = false
  var isPlaying = false
  var onPlayAudio: (() -> Void)?

  var body: some View {
    VStack(spacing: 0) {
      Image("Illustrations/error")
        .renderingMode(.template)
        .resizable()
        .aspectRatio(4 / 3, contentMode: .fit)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(maxWidth: 232)
        .accessibilityHidden(true)

      VStack(spacing: MemoraSpacing.sm) {
        Text("うまくいきませんでした")
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .accessibilityAddTraits(.isHeader)
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
        if showsRecordingRemains {
          Text("録音は残っています")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.top, MemoraSpacing.xl)

      Button("もう一度試す", action: retry)
        .buttonStyle(MemoraButtonStyle())
        .frame(minWidth: 154)
        .padding(.top, MemoraSpacing.xxl)

      if hasAudio, let onPlayAudio {
        Button(isPlaying ? "一時停止" : "音声を聞く", icon: isPlaying ? .pauseFill : .playFill,
               action: onPlayAudio)
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
          .frame(minWidth: 154)
          .padding(.top, MemoraSpacing.md)
      }

      if showsSummaryDiagnostics {
        NavigationLink("原因を確認") { SummaryDiagnosticsView() }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .padding(.top, MemoraSpacing.md)
      }
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: 320)
    .frame(maxWidth: .infinity)
  }
}
