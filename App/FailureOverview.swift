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

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .center, spacing: 0) {
      Image("Illustrations/error")
        .renderingMode(.template)
        .resizable()
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxWidth: 232)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)

      VStack(alignment: .center, spacing: MemoraSpacing.xs) {
        Text("うまくいきませんでした")
          .memoraCalmTitle(28)
          .accessibilityAddTraits(.isHeader)
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
          .lineSpacing(MemoraSpacing.xs)
        if showsRecordingRemains {
          Text("録音は残っています")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
        }
      }
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.top, MemoraSpacing.section)

      if hasAudio, let onPlayAudio {
        let retryButton = Button("もう一度試す", action: retry)
          .buttonStyle(MemoraButtonStyle())
        let audioButton = Button(isPlaying ? "一時停止" : "音声を聞く",
                                 icon: isPlaying ? .pauseFill : .playFill,
                                 action: onPlayAudio)
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
        if typeSize.isAccessibilitySize {
          VStack(spacing: MemoraSpacing.md) {
            retryButton
            audioButton
          }
          .padding(.top, MemoraSpacing.xl)
        } else {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: MemoraSpacing.md) {
              retryButton
              audioButton
            }
            VStack(spacing: MemoraSpacing.md) {
              retryButton
              audioButton
            }
          }
          .padding(.top, MemoraSpacing.xl)
        }
      } else {
        Button("もう一度試す", action: retry)
          .buttonStyle(MemoraButtonStyle())
          .padding(.top, MemoraSpacing.xl)
      }

      if showsSummaryDiagnostics {
        NavigationLink("原因を確認") { SummaryDiagnosticsView() }
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .padding(.top, MemoraSpacing.sm)
      }
    }
    .frame(maxWidth: .infinity, alignment: .center)
  }
}
