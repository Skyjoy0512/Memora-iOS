import SwiftUI

/// A failed record still keeps its audio and transcript. The screen states what
/// happened, what remains, and offers the one retry beside the error note.
struct FailureOverview: View {
  var message: String
  var retry: () -> Void
  var showsSummaryDiagnostics = false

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
      }
      .padding(.top, MemoraSpacing.xl)

      Button("もう一度試す", action: retry)
        .buttonStyle(MemoraButtonStyle())
        .frame(minWidth: 154)
        .padding(.top, MemoraSpacing.xxl)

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
