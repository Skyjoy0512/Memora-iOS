import SwiftUI

struct ImportProgressOverlay: View {
  /// Nil while the work cannot be measured, shown as an indeterminate bar.
  var progress: Double?

  var body: some View {
    ZStack {
      Color.black.opacity(0.22)
        .ignoresSafeArea()

      VStack(spacing: 16) {
        if let progress {
          MemoraProgressLine(value: progress, label: "取り込みの進み具合")
        } else {
          MemoraSpinner(label: "取り込み中")
        }

        VStack(spacing: 4) {
          Text("取り込んでいます")
            .font(MemoraTypography.rowTitle)
          Text("元のファイルを残して、内容を準備します")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
      }
      .padding(MemoraSpacing.xxl)
      .frame(maxWidth: 320)
      .background(.regularMaterial, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .padding(.horizontal, MemoraSpacing.screen)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isModal)
    .accessibilityLabel("音声を取り込み中")
    .accessibilityValue(progress.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "")
  }
}
